# Six-game performance check

Compared 407c5f1 with the December 31 optimization on the same Intel Mac and AMD Radeon Pro 5500M, Godot 4.8. The maximized viewport reported 4902 × 2638. The 3D pass now targets up to 1920 × 1080 pixels on Mobile and 1280 × 720 on Compatibility, preserving aspect ratio and native UI. The scale floor is 0.25.

Run `res://tests/FrameBench.tscn` from a disposable copy with a different application name and an empty save directory. Repeat with `--rendering-method gl_compatibility`. Use a real display with normal timing. Do not use fixed FPS. The benchmark switches Train rules and individual games may have independent saves.

The test boots Home, discards the preloaded Rescue instance, then measures instantiation through the first draw, 90 movement frames and 90 frames with a triggered reward for each activity. Each phase includes movement. The reward is a synthetic effect trigger and does not play an entire mission. Home is freshly instantiated between games. Each comparison is a single short run, sensitive to driver caches and other processes.

| Activity | Native entry ms before → after | Native worst walking frame ms before → after | Compatibility p95 reward ms before → after |
| --- | --- | --- | --- |
| Rescue | 1225 → 602 | 27.5 → 21.1 | 19.4 → 13.7 |
| Picnic | 829 → 176 | 80.4 → 40.0 | 27.3 → 22.2 |
| Garden | 591 → 140 | 75.9 → 17.3 | 29.0 → 15.2 |
| Toys | 529 → 106 | 84.1 → 27.9 | 23.0 → 17.8 |
| Train | 782 → 138 | 30.3 → 33.9 | 25.3 → 12.5 |
| Treehouse | 695 → 211 | 93.2 → 48.2 | 21.5 → 13.7 |

Native Home took 130–149 ms before and 15–16 ms after. Native boot was 5711 → 2967 ms. Frames over 34 ms during movement and rewards fell from six to two out of 1080. Typical frames remained 16.7 ms. The five orthographic cameras now use one shadow map. Native triangle counts fell but reported draw calls rose during walking. Compatibility draw calls fell, e.g. 1325 → 844 in Garden. Train patterns are lossless PNGs of the prior procedural artwork, including separate porthole masks.

Rescue on Compatibility was measured again separately after adding first-frame material warmup. Worst movement and reward frames went from 238.8 and 239.9 ms to 20.2 and 23.3 ms. Reopening the scene still took 4394 ms. The first Rescue launch from Home normally reuses a warm instance. Desktop OpenGL timing does not establish browser or phone performance.

Next check a long real session with repeated Home switches and a physical phone. Watch first-entry hitches in Picnic and Treehouse, browser shader compilation and Godot shutdown warnings. The older Rescue acceptance suite remains at 31 passes and 14 failures. Review its historical lightning and route assumptions separately. Preserve deliberate casting.
