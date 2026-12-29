# Wie die KI „Schwer“ lernt

`KroneNet` schätzt, wie viele Punkte eine Runde aus einem Stand noch bringt.
Seine Gewichte stehen in `lib/src/krone_net_weights.dart` und stammen aus etwa
60 000 Runden der KI gegen sich selbst mit zufälligen Packs.

Neu lernen muss es, wenn sich `KroneOutlook` ändert, also auch, wenn neue
Fähigkeiten oder Wirkungen dazukommen. Ein Test merkt das. Nach größeren
Änderungen an den Regeln lohnt es sich ebenfalls.

```sh
dart compile exe tool/play_rounds.dart -o /tmp/play_rounds
for seed in 1 2 3 4; do /tmp/play_rounds 600 $seed /tmp/runden$seed.bin & done; wait
pip install numpy torch
python tool/train.py 756 /tmp/runden*.bin   # 756 ist KroneOutlook.length
dart run bin/simulate.dart 100 1 schwer mittel 4 1,3
```
