These tiny synthetic recordings exercise the strict verification and decoder
callbacks for both on-device formats. No external or user audio is included.
Regenerate each format with:

```sh
ffmpeg -nostdin -v error -f lavfi -i sine=frequency=483:sample_rate=44100:duration=0.2 -ac 2 -map_metadata -1 -y official.mp3
ffmpeg -nostdin -v error -f lavfi -i sine=frequency=483:sample_rate=44100:duration=0.2 -ac 2 -map_metadata -1 -y official.flac
```
