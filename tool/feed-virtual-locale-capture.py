"""Produce clocked, synthetic stereo sound for an isolated Linux capture test."""
import math
import os
from pathlib import Path
import stat
import struct
import sys
import time


def main(pipe):
    if not stat.S_ISFIFO(pipe.lstat().st_mode):
        raise ValueError("Synthetic capture target must be a FIFO")
    fd = os.open(pipe, os.O_RDWR | os.O_NONBLOCK | os.O_NOFOLLOW)
    sample = 0
    try:
        while True:
            time.sleep(0.01)
            signal = (
                0.25 * math.sin(2 * math.pi * 523.25 * n / 48000)
                for n in range(sample, sample + 480)
            )
            packet = b"".join(struct.pack("<ff", value, value) for value in signal)
            try:
                os.write(fd, packet)
            except BlockingIOError:
                pass  # No capture is active yet; never grow a backlog on disk.
            sample += 480
    finally:
        os.close(fd)


if __name__ == "__main__":
    main(Path(sys.argv[1]))
