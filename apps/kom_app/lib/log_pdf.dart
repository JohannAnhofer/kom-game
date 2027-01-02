import 'dart:ui' as ui;

import 'package:card_core/card_core.dart' as core;
import 'package:card_core/card_core.dart' show tr;
import 'package:collection/collection.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart';

import 'round_log.dart';
import 'theme.dart';
import 'widgets/card_pictures.dart';
import 'widgets/playing_card.dart'
    show CardFigure, cardAspect, drawCardForPrint, tarockPicture;

/// Das Protokoll von [rounds] als PDF zum Verschicken und Drucken. Es enthält
/// genau das, was auch auf dem Bildschirm zu sehen ist.
///
/// [you] ist der Name dessen, der im Protokoll „Du“ heißt; leer, wenn
/// unbekannt.
Future<Uint8List> roundLogPdf({
  required String game,
  required String you,
  required DateTime time,
  required List<RoundLog> rounds,
}) async {
  final [text, bold, display] = [
    for (final name in ['Cabin-400', 'Cabin-700', 'Rokkitt-800'])
      Font.ttf(await rootBundle.load('fonts/$name.ttf')),
  ];
  final pictures = _CardImages();
  for (final log in rounds) {
    await pictures.add(log);
  }
  String two(int n) => '$n'.padLeft(2, '0');
  final date = tr(
    '${two(time.day)}.${two(time.month)}.${time.year}, '
        '${two(time.hour)}:${two(time.minute)} Uhr',
    '${time.year}-${two(time.month)}-${two(time.day)}, '
        '${two(time.hour)}:${two(time.minute)}',
  );
  final page = _LogPages(pictures, display);
  final pdf =
      Document(
        title: tr('Protokoll $game', 'Log $game'),
        creator: 'Cards of Magic',
      )..addPage(
        MultiPage(
          pageTheme: PageTheme(
            pageFormat: PdfPageFormat.a4,
            margin: const EdgeInsets.symmetric(horizontal: 48, vertical: 42),
            theme: ThemeData.withFont(base: text, bold: bold).copyWith(
              defaultTextStyle: TextStyle(
                font: text,
                fontNormal: text,
                fontBold: bold,
                fontSize: 11,
                color: _ink,
              ),
            ),
          ),
          // Lange Partien haben viele Seiten.
          maxPages: 1000,
          footer: (context) => Container(
            alignment: Alignment.centerRight,
            margin: const EdgeInsets.only(top: 10),
            child: Text(
              tr(
                '$game, Seite ${context.pageNumber} von ${context.pagesCount}',
                '$game, page ${context.pageNumber} of ${context.pagesCount}',
              ),
              style: const TextStyle(fontSize: 9, color: _faint),
            ),
          ),
          build: (context) => [
            Text(tr('Protokoll $game', 'Log $game'), style: page.heading(24)),
            SizedBox(height: 4),
            Text(
              tr(
                'Cards of Magic, $date. '
                    '„Du“ ist ${you.isEmpty ? 'die Person, die das Protokoll geteilt hat' : you}.',
                'Cards of Magic, $date. “You” is '
                    '${you.isEmpty ? 'the person who shared this log' : you}.',
              ),
              style: const TextStyle(color: _faint),
            ),
            for (final log in rounds) ...page.round(log),
          ],
        ),
      );
  return pdf.save();
}

PdfColor _color(ui.Color color) => PdfColor.fromInt(color.toARGB32());

final _ink = _color(KomColors.ink);
final _accent = _color(KomColors.railDark);
const _faint = PdfColor.fromInt(0xFF6A6560);

/// Kartenbilder, jedes nur einmal gezeichnet und eingebettet.
class _CardImages {
  final Map<(core.TableCard, CardFigure?), ImageProvider> _images = {};

  static const _size = ui.Size(140, 140 * cardAspect);

  ImageProvider of(core.TableCard card, CardFigure? figure) =>
      _images[(card, figure)]!;

  Future<void> add(RoundLog log) async {
    for (final (_, cards) in [...log.opening, ...log.closing]) {
      await _addAll(cards, log.figures);
    }
    for (final row in log.rows) {
      switch (row) {
        case (int(), final LogTrick trick):
          if (!log.shows(trick)) continue;
          for (final (_, cards) in trick.plays) {
            await _addAll(cards, log.figures);
          }
        case (String(), final List<core.TableCard> cards):
          await _addAll(cards, log.figures);
      }
    }
  }

  Future<void> _addAll(
    List<core.TableCard> cards,
    Map<core.TableCard, CardFigure> figures,
  ) async {
    for (final card in cards) {
      final key = (card, figures[card]);
      if (!_images.containsKey(key)) _images[key] = await _draw(card, key.$2);
    }
  }

  static Future<ImageProvider> _draw(
    core.TableCard card,
    CardFigure? figure,
  ) async {
    for (final asset in [?figure?.picture, ?tarockPicture(card)]) {
      if (CardPictures.instance[asset] == null) {
        await CardPictures.instance.load(asset);
      }
    }
    final recorder = ui.PictureRecorder();
    drawCardForPrint(ui.Canvas(recorder), _size, card, figure);
    final picture = recorder.endRecording();
    final image = await picture.toImage(
      _size.width.round(),
      _size.height.round(),
    );
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    return MemoryImage(png!.buffer.asUint8List());
  }
}

/// Setzt die Runden, ähnlich wie das Protokoll auf dem Bildschirm.
class _LogPages {
  _LogPages(this.pictures, this.display);
  final _CardImages pictures;
  final Font display;

  static const _cardWidth = 30.0;

  /// So viele Karten oder Zeilen stehen höchstens in einem Block.
  static const _blockSize = 15;

  TextStyle heading(double size) => TextStyle(
    font: display,
    fontNormal: display,
    fontSize: size,
    color: _accent,
  );

  /// Jede Zeile für sich, damit die Seite dazwischen umbrechen kann.
  List<Widget> round(RoundLog log) => [
    NewPage(freeSpace: 190),
    SizedBox(height: 18),
    Text(log.title, style: heading(18)),
    if (log.summary.isNotEmpty) Text(log.summary),
    if (log.opening.isNotEmpty) ...[
      ..._title(log.openingTitle),
      for (final line in log.opening) _line(line, log),
    ],
    ..._title(tr('Gespielte Karten', 'Cards played')),
    if (log.course.isEmpty) Text(tr('Noch keine', 'None yet')),
    if (log.hidesOlder)
      Text(
        tr(
          'Ältere Stiche sind bis zum Ende der Runde verdeckt.',
          'Older tricks stay hidden until the end of the round.',
        ),
      ),
    for (final row in log.rows)
      if (row case (final int number, final LogTrick trick))
        ..._trick(number, trick, log)
      else
        _line(row as LogLine, log),
    if (log.closing.isNotEmpty) ...[
      ..._title(log.closingTitle),
      for (final line in log.closing) _line(line, log),
    ],
  ];

  /// Eine Überschrift steht nie allein unten auf der Seite.
  List<Widget> _title(String text) => [
    NewPage(freeSpace: 90),
    Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 3),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.bold,
          color: _accent,
        ),
      ),
    ),
  ];

  Widget _line(LogLine line, RoundLog log) {
    final (text, cards) = line;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: cards.isEmpty
          ? Text(text)
          : Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 3,
              children: [Text(text), _cards(cards, log.figures)],
            ),
    );
  }

  /// Meist ein Block. Nur sehr lange Stiche werden geteilt, denn ein Block
  /// muss auf eine Seite passen.
  List<Widget> _trick(int number, LogTrick trick, RoundLog log) {
    final winner = trick.winner;
    final visible = log.shows(trick);
    final best = trick.plays.lastIndexWhere((play) => play.$1 == winner);
    final plays = [
      if (visible)
        for (final (i, (player, cards)) in trick.plays.indexed)
          _played(
            log.nameOf(player),
            _cards(cards, log.figures),
            wins: i == best,
          ),
    ];
    final notes = [
      if (!visible)
        tr(
          'verdeckt bis zum Ende der Runde',
          'hidden until the end of the round',
        ),
      if (visible)
        for (final MapEntry(key: reason, value: players) in trick.idle.entries)
          '$reason: ${players.map(log.nameOf).join(', ')}',
      ...trick.remarks,
      if (visible) ...trick.details,
    ];
    final blocks = [
      for (final part in plays.slices(_blockSize))
        <Widget>[Wrap(spacing: 8, runSpacing: 4, children: part)],
    ];
    for (final (i, part) in notes.slices(_blockSize).indexed) {
      final lines = [for (final note in part) Text(note)];
      if (i == 0 && blocks.isNotEmpty) {
        blocks.last.addAll(lines);
      } else {
        blocks.add(lines);
      }
    }
    return [
      for (final (i, block) in blocks.indexed)
        Inseparable(
          child: Padding(
            padding: EdgeInsets.only(top: i == 0 ? 6 : 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 70,
                  child: i > 0
                      ? null
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(height: 8),
                            Text(tr('$number. Stich', 'Trick $number')),
                            if (winner != null || !log.isOver)
                              Text(
                                winner == null
                                    ? tr('offen', 'open')
                                    : log.nameOf(winner),
                                maxLines: 1,
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                          ],
                        ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: block,
                  ),
                ),
              ],
            ),
          ),
        ),
    ];
  }

  Widget _played(String name, Widget cards, {required bool wins}) => Column(
    children: [
      cards,
      SizedBox(height: 1),
      Text(
        name,
        style: TextStyle(
          fontSize: 9,
          fontWeight: wins ? FontWeight.bold : FontWeight.normal,
        ),
      ),
    ],
  );

  Widget _cards(
    List<core.TableCard> cards,
    Map<core.TableCard, CardFigure> figures,
  ) {
    const height = _cardWidth * cardAspect;
    // Auch viele gleiche Karten bleiben in der Zeile.
    final step = cards.length > 8 ? _cardWidth * 0.4 : _cardWidth * 0.56;
    return SizedBox(
      width: _cardWidth + step * (cards.length - 1),
      height: height,
      child: Stack(
        children: [
          for (final (i, card) in cards.indexed)
            Positioned(
              left: i * step,
              top: 0,
              child: Image(
                pictures.of(card, figures[card]),
                width: _cardWidth,
                height: height,
              ),
            ),
        ],
      ),
    );
  }
}
