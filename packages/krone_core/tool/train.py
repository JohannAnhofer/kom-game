"""Lernt aus den Runden von play_rounds.dart, wie gut ein Stand ist.

    python tool/train.py 756 runden*.bin

Die Zahl ist KroneOutlook.length. Schreibt lib/src/krone_net_weights.dart.
Braucht numpy und torch.
"""

import base64
import struct
import sys
import textwrap
from pathlib import Path

import numpy as np
import torch
from torch import nn

WIDE, NARROW = 32, 16
EPOCHS, BATCH = 5, 2048
TARGET = Path(__file__).parent.parent / "lib/src/krone_net_weights.dart"


def load(path):
    data = Path(path).read_bytes()
    values, counts, at = [], [], 0
    is_header = np.zeros(len(data), bool)
    while at < len(data):
        value, count = struct.unpack_from("<fI", data, at)
        values.append(value)
        counts.append(count)
        is_header[at : at + 8] = True
        at += 8 + 6 * count
    rest = np.frombuffer(data, np.uint8)[~is_header].tobytes()
    inputs = np.frombuffer(rest, np.dtype([("at", "<u2"), ("value", "<f4")]))
    return (
        np.array(values, np.float32),
        np.array(counts),
        inputs["at"].astype(np.int64),
        inputs["value"].copy(),
    )


class Net(nn.Module):
    def __init__(self, length):
        super().__init__()
        self.rows = nn.EmbeddingBag(length, WIDE, mode="sum")
        nn.init.normal_(self.rows.weight, 0, 0.05)
        self.base = nn.Parameter(torch.zeros(WIDE))
        self.second = nn.Linear(WIDE, NARROW)
        self.last = nn.Linear(NARROW, 1)

    def forward(self, at, starts, values):
        first = self.rows(at, starts, per_sample_weights=values) + self.base
        return self.last(self.second(first.relu()).relu()).squeeze(1)


def write(net):
    weights = np.concatenate(
        [
            part.detach().numpy().ravel()
            for part in (
                net.rows.weight,
                net.base,
                net.second.weight,
                net.second.bias,
                net.last.weight,
                net.last.bias,
            )
        ]
    )
    scale = int(32767 / np.abs(weights).max())
    text = base64.b64encode((weights * scale).round().astype("<i2").tobytes())
    lines = "\n".join(f"    '{t}'" for t in textwrap.wrap(text.decode(), 74))
    TARGET.write_text(
        "// Von tool/train.py geschrieben, nicht von Hand ändern.\n\n"
        "/// Die Gewichte für `KroneNet`, je zwei Bytes in Base64.\n"
        f"const kroneNetWeights =\n{lines};\n\n"
        "/// So viel größer sind sie dort gespeichert.\n"
        f"const kroneNetScale = {scale}.0;\n"
    )


def main():
    torch.manual_seed(0)
    parts = [load(path) for path in sys.argv[2:]]
    values, counts, at, inputs = (np.concatenate(p) for p in zip(*parts))
    ends = np.concatenate([[0], np.cumsum(counts)])
    at, inputs, values = map(torch.from_numpy, (at, inputs, values))

    def batch(rows):
        starts = np.concatenate([[0], np.cumsum(counts[rows])])
        pick = np.repeat(ends[rows] - starts[:-1], counts[rows])
        pick = torch.from_numpy(pick + np.arange(starts[-1]))
        return at[pick], torch.from_numpy(starts[:-1]), inputs[pick]

    # Die letzten Runden bleiben zum Prüfen übrig.
    known = int(len(counts) * 0.93)
    fresh = np.arange(known, len(counts))
    spread = values[fresh].var()
    net = Net(int(sys.argv[1]))
    steps = known // BATCH
    optimizer = torch.optim.AdamW(net.parameters(), weight_decay=0.02)
    schedule = torch.optim.lr_scheduler.OneCycleLR(
        optimizer, 0.004, total_steps=EPOCHS * steps + 1
    )
    for epoch in range(EPOCHS):
        order = np.random.default_rng(epoch).permutation(known)
        for step in range(steps):
            rows = np.sort(order[step * BATCH : (step + 1) * BATCH])
            loss = ((net(*batch(rows)) - values[rows]) ** 2).mean()
            optimizer.zero_grad()
            loss.backward()
            optimizer.step()
            schedule.step()
        with torch.no_grad():
            chunks = np.array_split(fresh, len(fresh) // 8192 + 1)
            guess = torch.cat([net(*batch(rows)) for rows in chunks])
        error = ((guess - values[fresh]) ** 2).mean()
        print(f"Durchgang {epoch + 1}: erklärt {1 - error / spread:.1%}")
    write(net)


if __name__ == "__main__":
    main()
