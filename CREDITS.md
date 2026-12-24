# LIYA credits

The bedroom footfalls combine Joseph SARDIN’s [Slipper on tiling](https://bigsoundbank.com/steps-slipper-on-tiling-s0179.html) and [Steps on a Wooden Floor #1](https://bigsoundbank.com/steps-on-a-wooden-floor-1-s1515.html) from BigSoundBank, both CC0. The clips were trimmed, filtered and mixed for hardwood and rugs. Rebuild the local bank with `python tools/prepare_steps.py 0179.wav 1515.wav desktop/room_steps.wav` using NumPy and FFmpeg.

The desktop build uses [Godot](https://github.com/godotengine/godot) under the MIT license. [Godot's third-party notices](https://github.com/godotengine/godot/blob/4.8-stable/COPYRIGHT.txt) include the libraries shipped with the engine.

The empty bedroom uses the CC0 [Oak Veneer 01](https://polyhaven.com/a/oak_veneer_01) by Jenelle van Heerden, [Plastered Wall 02](https://polyhaven.com/a/plastered_wall_02) by Charlotte Baglioni and [Wood Floor](https://polyhaven.com/a/wood_floor) by Dimitrios Savva. Its geometry and door hardware were authored in Blender for LIYA.

| Bundled project | License |
| --- | --- |
| [Jolt Physics](https://github.com/jrouwe/JoltPhysics) | MIT |
| [Recast Navigation](https://github.com/recastnavigation/recastnavigation) | zlib |
| [meshoptimizer](https://github.com/zeux/meshoptimizer) | MIT |
| [FastNoise Lite](https://github.com/Auburn/FastNoiseLite) | MIT |

The character lab uses animation data from [Quaternius and KinemIQ](https://github.com/Kinemiq/free-game-animations) under CC0 1.0 and [CMU Graphics Lab](https://mocap.cs.cmu.edu/) motion data under the database terms. [Poly Haven](https://polyhaven.com/a/rough_linen) supplied the CC0 linen normal map. The local [FFmpeg](https://github.com/FFmpeg/FFmpeg) GPLv3-enabled build encodes the motion reviews. Windows System.Speech generates the optional local voice sample.

[Blender](https://github.com/blender/blender) is an external authoring tool under GPL-3.0-or-later. The original character is FREE 3 by AnimeFreak. See the [asset manifest](assets/manifest.md) for the embedded VRM conditions, animation sources and texture credits. The other six suggested repositories are not dependencies.
