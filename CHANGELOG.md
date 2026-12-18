# Changelog

## [0.14.1](https://github.com/kawre/mochi.nvim/compare/v0.14.0...v0.14.1) (2026-12-18)


### Bug Fixes

* **input:** keys of the view's components are Vim's while an input has the focus ([#134](https://github.com/kawre/mochi.nvim/issues/134)) ([58fbee3](https://github.com/kawre/mochi.nvim/commit/58fbee3dc958c4aa476aed22987ea8285cb70513))
* **input:** u, &lt;C-r&gt; and word motions in an input edited in place ([#135](https://github.com/kawre/mochi.nvim/issues/135)) ([9c9e796](https://github.com/kawre/mochi.nvim/commit/9c9e796ca990cc5c753afa7924de6134711bd8a8))

## [0.14.0](https://github.com/kawre/mochi.nvim/compare/v0.13.1...v0.14.0) (2026-12-11)


### Features

* **util:** fall back from Nerd Font icons for users without one ([#124](https://github.com/kawre/mochi.nvim/issues/124)) ([55c4bd2](https://github.com/kawre/mochi.nvim/commit/55c4bd2d16596bff6a0176157e3941c6e7203da7))
* **window:** ? lists every window's keys ([#123](https://github.com/kawre/mochi.nvim/issues/123)) ([be159a9](https://github.com/kawre/mochi.nvim/commit/be159a9f075d8a35de0423ac3077ef40e74bc080))


### Bug Fixes

* **view:** a view hovers by its own window's cursor, not the current one ([#132](https://github.com/kawre/mochi.nvim/issues/132)) ([e0fdf3c](https://github.com/kawre/mochi.nvim/commit/e0fdf3c3e63195329ee894accf28dc77ea534d5b))
* **view:** keep windows from scrolling sideways off the frame ([#122](https://github.com/kawre/mochi.nvim/issues/122)) ([434f02b](https://github.com/kawre/mochi.nvim/commit/434f02bc9fb3ab68871ded24fa916723ea01aa8d))
* **window:** closing a popup gives the cursor back to the window it came from ([#127](https://github.com/kawre/mochi.nvim/issues/127)) ([9f66eac](https://github.com/kawre/mochi.nvim/commit/9f66eacc7a1475f662b020a8391d118f27c8fc43))

## [0.13.1](https://github.com/kawre/mochi.nvim/compare/v0.13.0...v0.13.1) (2026-12-09)


### Bug Fixes

* **cmd:** make :Mochi work without setup() ([#121](https://github.com/kawre/mochi.nvim/issues/121)) ([48ea940](https://github.com/kawre/mochi.nvim/commit/48ea9406f42ef2db15be9a702521dce2d93cf250))

## [0.13.0](https://github.com/kawre/mochi.nvim/compare/v0.12.0...v0.13.0) (2026-12-06)


### Features

* **progress:** size the bar as HTML &lt;progress&gt; does ([#119](https://github.com/kawre/mochi.nvim/issues/119)) ([fd51f2e](https://github.com/kawre/mochi.nvim/commit/fd51f2e8503c367c4ba94c519ed0ba1bda9df334))
* the global Mochi is there at startup, without require("mochi") ([#117](https://github.com/kawre/mochi.nvim/issues/117)) ([f22beb2](https://github.com/kawre/mochi.nvim/commit/f22beb2ab24a0ddf5ae022d9f4c7adb59a5014f8))


### Bug Fixes

* **devkit,picker,docs:** check.dump shows focused inputs, picker suffixes fit, items functions stop looping ([#113](https://github.com/kawre/mochi.nvim/issues/113)) ([b54496c](https://github.com/kawre/mochi.nvim/commit/b54496c5cd97548ae7cf6d45c82393ba545e4554))
* **devkit:** check.leaks() leaves out timers that other plugins make ([#118](https://github.com/kawre/mochi.nvim/issues/118)) ([de83421](https://github.com/kawre/mochi.nvim/commit/de83421376bf4a27e878e881671cf56704925504))
* **skill:** a failing check fails the command, examples clean up on close ([#116](https://github.com/kawre/mochi.nvim/issues/116)) ([09d4a71](https://github.com/kawre/mochi.nvim/commit/09d4a714f7a423872832d14735ed4e17f8959319))

## [0.12.0](https://github.com/kawre/mochi.nvim/compare/v0.11.0...v0.12.0) (2026-12-06)


### Features

* **devkit:** screenshot draws m.image images where they would go ([#106](https://github.com/kawre/mochi.nvim/issues/106)) ([f6881b7](https://github.com/kawre/mochi.nvim/commit/f6881b7aacedfad9cacf93bb2c7f47e8b2bda2d4))
* **picker:** support dim option on float pickers ([#93](https://github.com/kawre/mochi.nvim/issues/93)) ([1d844f0](https://github.com/kawre/mochi.nvim/commit/1d844f0420cc57c0253bc53520cb53f7b3a9a4af))
* **playground:** start a new playground file with the README's example ([#98](https://github.com/kawre/mochi.nvim/issues/98)) ([033bf1c](https://github.com/kawre/mochi.nvim/commit/033bf1cbaedfca61f876ef1c32cada1e6e9baf42))


### Bug Fixes

* **animate:** stop clock immediately on last stop() and drain held jobs on forced flush ([#90](https://github.com/kawre/mochi.nvim/issues/90)) ([00b5b0f](https://github.com/kawre/mochi.nvim/commit/00b5b0f259f2b913d3a73aec87de97cef9563ae0))
* **ci:** document the Actions policy the labeler needs ([#107](https://github.com/kawre/mochi.nvim/issues/107)) ([8524d22](https://github.com/kawre/mochi.nvim/commit/8524d2287a668f06b3fb277987aa52df0d212e98))
* **ci:** leave release pull requests unlabeled ([#108](https://github.com/kawre/mochi.nvim/issues/108)) ([051c5bf](https://github.com/kawre/mochi.nvim/commit/051c5bf90553c472ec25c9d7512a170ee26c8a00))
* **devkit:** screenshot types its keys once the UI the script scheduled has drawn ([#105](https://github.com/kawre/mochi.nvim/issues/105)) ([58ad31e](https://github.com/kawre/mochi.nvim/commit/58ad31e1064155eaf187d398aeec34dce10be7c3))
* **grid:** min_width lets a fraction column be narrower than its content ([#112](https://github.com/kawre/mochi.nvim/issues/112)) ([8020bda](https://github.com/kawre/mochi.nvim/commit/8020bda2492b75dd0a366413c66c343735f92296))
* **use_key:** accept a list of modes in opts.mode ([#95](https://github.com/kawre/mochi.nvim/issues/95)) ([5cc4db4](https://github.com/kawre/mochi.nvim/commit/5cc4db40259526549fcd4b76a93e4a20c9b4e262))
* **util,devkit:** give Track role a background and enable termguicolors in screenshot ([#92](https://github.com/kawre/mochi.nvim/issues/92)) ([1fbee98](https://github.com/kawre/mochi.nvim/commit/1fbee98e62569849c845400dc82a3578a0162957))

## [0.11.0](https://github.com/kawre/mochi.nvim/compare/v0.10.0...v0.11.0) (2026-12-05)


### Features

* **devkit:** an inspector that shows its keys and the frame time, without the ~ ([#86](https://github.com/kawre/mochi.nvim/issues/86)) ([de77711](https://github.com/kawre/mochi.nvim/commit/de77711c6e0e28c656109c7012709aad1c22fbc9))
* **showcase:** readable titles over the night sky, and a livelier tag ([#83](https://github.com/kawre/mochi.nvim/issues/83)) ([607d439](https://github.com/kawre/mochi.nvim/commit/607d43924dfd6db638b13ff81e99e49880a8c4c3))
* **showcase:** the title card is on screen from the first frame ([#85](https://github.com/kawre/mochi.nvim/issues/85)) ([788e704](https://github.com/kawre/mochi.nvim/commit/788e70457feb9d2276e9aa02445cb91621521e9d))


### Bug Fixes

* **devkit:** screenshot borders line up, and key hints in the skill ([#79](https://github.com/kawre/mochi.nvim/issues/79)) ([bbda2fa](https://github.com/kawre/mochi.nvim/commit/bbda2fa3a42b4aca34fca6d9dee5fc174c64758b))
* **devkit:** the inspector shows how fast a frame could go, and skips empty commits ([#87](https://github.com/kawre/mochi.nvim/issues/87)) ([fc12a5b](https://github.com/kawre/mochi.nvim/commit/fc12a5b91a9018e534f1400c1cbefad62619003c))
* **layout:** show brings back a layout that hide hid ([#89](https://github.com/kawre/mochi.nvim/issues/89)) ([73cbbfa](https://github.com/kawre/mochi.nvim/commit/73cbbfaa60a710ad3b1d5f950f30523c87152b64))
* **view:** release destroy references and restore design.md source ([#81](https://github.com/kawre/mochi.nvim/issues/81)) ([de777cd](https://github.com/kawre/mochi.nvim/commit/de777cd10e6126d52e9c585ca150248a5bc8836d))

## [0.10.0](https://github.com/kawre/mochi.nvim/releases/tag/v0.10.0) (2026-12-05)


### ⚠ BREAKING CHANGES

* rename markup.nvim to mochi.nvim ([#68](https://github.com/kawre/mochi.nvim/issues/68))

### Features

* **devkit:** choose the browser that takes the screenshot PNG ([#76](https://github.com/kawre/mochi.nvim/issues/76)) ([909de72](https://github.com/kawre/mochi.nvim/commit/909de72c554b85fbb6173a0df01ac9df57415981))
* restore Mochi.list ([#71](https://github.com/kawre/mochi.nvim/issues/71)) ([5d1d169](https://github.com/kawre/mochi.nvim/commit/5d1d169b8b3315e4ecaccf3e8855edbd023b8125))
* **view:** snap by columns, and a skill that centers dashboards ([#77](https://github.com/kawre/mochi.nvim/issues/77)) ([3319a2d](https://github.com/kawre/mochi.nvim/commit/3319a2df0d72bdd7ecf0f408b269588eeeea0456))


### Bug Fixes

* **docs:** take inline-table param types from the source ([#75](https://github.com/kawre/mochi.nvim/issues/75)) ([929f8e0](https://github.com/kawre/mochi.nvim/commit/929f8e009d560971fa800056c5e571dd8b4fc5f0))
* **view:** a jump out of a column lands where it was aimed ([#78](https://github.com/kawre/mochi.nvim/issues/78)) ([1ec31bc](https://github.com/kawre/mochi.nvim/commit/1ec31bcda5d406b688a2d869b245e21c27e6e628))


### Code Refactoring

* rename markup.nvim to mochi.nvim ([#68](https://github.com/kawre/mochi.nvim/issues/68)) ([c48591f](https://github.com/kawre/mochi.nvim/commit/c48591fecfc3d1da49faf360d14e3d75f06cf1ef))

The first release as mochi.nvim. The project was called markup.nvim before; its earlier history is in git.
