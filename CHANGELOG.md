## [1.50.6](https://github.com/BaconDroid/rakuyomi/compare/v1.50.5...v1.50.6) (2027-01-01)


### Bug Fixes

* **ui:** show and update the chapter download progress ([#106](https://github.com/BaconDroid/rakuyomi/issues/106)) ([5d26bc3](https://github.com/BaconDroid/rakuyomi/commit/5d26bc3be5b32e621eded4e320d892071d6a6c33))

## [1.50.5](https://github.com/BaconDroid/rakuyomi/compare/v1.50.4...v1.50.5) (2026-12-30)


### Bug Fixes

* **frontend:** normalize mark chapters response count ([08eade5](https://github.com/BaconDroid/rakuyomi/commit/08eade553eb9f1291a9edf32b62816ee7e793af4))

## [1.50.4](https://github.com/BaconDroid/rakuyomi/compare/v1.50.3...v1.50.4) (2026-12-30)


### Bug Fixes

* **frontend:** bound language labels in source listings ([1f6721b](https://github.com/BaconDroid/rakuyomi/commit/1f6721ba6c1ed788b7320d36cdab9b280ee3b9ae))

## [1.50.3](https://github.com/BaconDroid/rakuyomi/compare/v1.50.2...v1.50.3) (2026-12-29)


### Bug Fixes

* **frontend:** avoid shadowing gettext in cover sizing ([11b0bfc](https://github.com/BaconDroid/rakuyomi/commit/11b0bfc9d989a5e51486fd328d0215139805a92f))

## [1.50.2](https://github.com/BaconDroid/rakuyomi/compare/v1.50.1...v1.50.2) (2026-12-29)


### Bug Fixes

* **frontend:** restore the Continue Reading confirmation ([6a02881](https://github.com/BaconDroid/rakuyomi/commit/6a02881814472e8ccde41f774a5468ee9cceed6b))

## [1.50.1](https://github.com/BaconDroid/rakuyomi/compare/v1.50.0...v1.50.1) (2026-12-29)


### Bug Fixes

* **release:** trigger v1.50.1 for post-v1.50.0 main ([1176ae1](https://github.com/BaconDroid/rakuyomi/commit/1176ae1823e21c2a83848809d9aac9cd4810dcfd))

# [1.50.0](https://github.com/BaconDroid/rakuyomi/compare/v1.49.0...v1.50.0) (2026-12-29)


### Bug Fixes

* **frontend:** recognize SQLite disk-full startup error ([63d76c3](https://github.com/BaconDroid/rakuyomi/commit/63d76c35b570332d99901c4797e962d8e771ba52))


### Features

* **frontend:** add update-all button for outdated sources ([fd38901](https://github.com/BaconDroid/rakuyomi/commit/fd38901d471b735492e22f74e48318bf82299bce))
* **frontend:** explain startup errors in plain words ([43a23e5](https://github.com/BaconDroid/rakuyomi/commit/43a23e5ad059ac08f74e9ed2a5f9814857aa80fd))

# [1.49.0](https://github.com/BaconDroid/rakuyomi/compare/v1.48.0...v1.49.0) (2026-12-29)


### Bug Fixes

* **build:** compile translations in Nix package and clean CI/docs ([5370846](https://github.com/BaconDroid/rakuyomi/commit/5370846af1a245339078df2d37017fede534d2bf))
* **frontend:** show source list examples again ([#103](https://github.com/BaconDroid/rakuyomi/issues/103)) ([ca8af13](https://github.com/BaconDroid/rakuyomi/commit/ca8af1301e1a12042851b0214db94c647a96fefe))
* **tests:** drop leftover doc comment and tidy stripped test files ([9dbee0d](https://github.com/BaconDroid/rakuyomi/commit/9dbee0d9e492cf996409e81b22fd0ec20f4f260d))


### Features

* **frontend:** add ISO 639-3 fallback for language names ([607663b](https://github.com/BaconDroid/rakuyomi/commit/607663ba7eb5600da937f8fffcd74ba944cfa8a7))
* **frontend:** normalize source languages and show display names ([4173dbb](https://github.com/BaconDroid/rakuyomi/commit/4173dbb601147a5f7aeff60045e5c045a2e094f7))


### Performance Improvements

* **backend:** share clients, cache indexes and coalesce sync ([dc4267a](https://github.com/BaconDroid/rakuyomi/commit/dc4267a1ae1ead4a630f3285319915f6bece73fb))
* **backend:** trim payloads, reuse canvas pixels and bound runtime threads ([be78b8a](https://github.com/BaconDroid/rakuyomi/commit/be78b8acf13f415d63b7cc5cf370f93fbdfc7a23))

# [1.48.0](https://github.com/BaconDroid/rakuyomi/compare/v1.47.1...v1.48.0) (2026-12-28)


### Features

* fit details, ship without source lists and share the start flow ([#102](https://github.com/BaconDroid/rakuyomi/issues/102)) ([540538b](https://github.com/BaconDroid/rakuyomi/commit/540538b5aa243ca85c19002c18bf546b39075fd6))

## [1.47.1](https://github.com/BaconDroid/rakuyomi/compare/v1.47.0...v1.47.1) (2026-12-28)


### Bug Fixes

* **backend:** probe staged sources before replacing an install ([377a2bd](https://github.com/BaconDroid/rakuyomi/commit/377a2bd80aa06edba8d8435a46aff61be936259a))
* **backend:** reject failed downloads and validate sources first ([#98](https://github.com/BaconDroid/rakuyomi/issues/98)) ([47f1705](https://github.com/BaconDroid/rakuyomi/commit/47f1705d04b45dc2ef9cbf7319ca76a82db507af))
* **chapters:** compare volume then chapter for adjacent chapters ([73cef6a](https://github.com/BaconDroid/rakuyomi/commit/73cef6af49c8c5b1e4b316a9b2547d4146af79d9))
* **chapters:** keep mixed lists and date candidates safe ([876defa](https://github.com/BaconDroid/rakuyomi/commit/876defa9aaa3b4e1d3085460400c7eb002526c67))
* **chapters:** refresh offline, use shown order and guard locked ([#95](https://github.com/BaconDroid/rakuyomi/issues/95)) ([6205915](https://github.com/BaconDroid/rakuyomi/commit/6205915f45ede61064ecef6124fcb36ba347b79d))
* **details:** show descriptions as plain text ([#96](https://github.com/BaconDroid/rakuyomi/issues/96)) ([4461645](https://github.com/BaconDroid/rakuyomi/commit/44616456190c002aa6ec576a1504184a68c9abe7))
* **frontend:** ignore left and up swipes on manga info ([8304ff1](https://github.com/BaconDroid/rakuyomi/commit/8304ff14912489ea58b31e45b5e474df464bf6d8))
* **frontend:** keep markdown plain text and cover listing fixes ([53b5579](https://github.com/BaconDroid/rakuyomi/commit/53b557926b132de83050ddc64c1adf6d963c43cc))
* **shared:** implement FromStr for TrackingService ([#92](https://github.com/BaconDroid/rakuyomi/issues/92)) ([2843538](https://github.com/BaconDroid/rakuyomi/commit/28435387283a492c3c0bdaf1c18d487c53b6c2ab))
* source URLs, APK names, download logs and dialog texts ([b0d4a82](https://github.com/BaconDroid/rakuyomi/commit/b0d4a8268d433dc87442581870147067da4dbfb3))
* **storage:** count only chapter files, share the size limit ([#97](https://github.com/BaconDroid/rakuyomi/issues/97)) ([73f59ac](https://github.com/BaconDroid/rakuyomi/commit/73f59acd2ea145811530304cb4395cd8fd27a828))
* **ui:** notifications, job progress and list memory ([#94](https://github.com/BaconDroid/rakuyomi/issues/94)) ([60e7365](https://github.com/BaconDroid/rakuyomi/commit/60e7365551d44ddd1be25f744f01368880e46ef0)), closes [#52](https://github.com/BaconDroid/rakuyomi/issues/52)

# [1.47.0](https://github.com/BaconDroid/rakuyomi/compare/v1.46.5...v1.47.0) (2026-12-23)


### Bug Fixes

* **e2e:** let the testing plugin load and accept large UI dumps ([#87](https://github.com/BaconDroid/rakuyomi/issues/87)) ([fafc538](https://github.com/BaconDroid/rakuyomi/commit/fafc5388b77bfbe5dbfb0b03880422a227a8593a))


### Features

* release the Phase 1 simplification ([1b29b45](https://github.com/BaconDroid/rakuyomi/commit/1b29b45f2c8655633cf0da4d7036c779468f1940)), closes [88-#90](https://github.com/88-/issues/90)

## [1.46.5](https://github.com/BaconDroid/rakuyomi/compare/v1.46.4...v1.46.5) (2026-12-19)


### Bug Fixes

* **source:** correct fractional seconds and HTTP date zones ([#84](https://github.com/BaconDroid/rakuyomi/issues/84)) ([d3c8a66](https://github.com/BaconDroid/rakuyomi/commit/d3c8a664cb23ea1fa3f1d9c043dec79d358e64b6))

## [1.46.4](https://github.com/BaconDroid/rakuyomi/compare/v1.46.3...v1.46.4) (2026-12-19)


### Bug Fixes

* **storage:** create the poster directory from one path snapshot ([#85](https://github.com/BaconDroid/rakuyomi/issues/85)) ([6b445b7](https://github.com/BaconDroid/rakuyomi/commit/6b445b7721be36dcd1168d40b7bcdd8d85c43990))

## [1.46.3](https://github.com/BaconDroid/rakuyomi/compare/v1.46.2...v1.46.3) (2026-12-19)


### Bug Fixes

* **source:** honor current and ISO timezones in next parse_date ([#83](https://github.com/BaconDroid/rakuyomi/issues/83)) ([d1958c6](https://github.com/BaconDroid/rakuyomi/commit/d1958c6bd806033b5d9b319dbb65070ded0e2b76))

## [1.46.2](https://github.com/BaconDroid/rakuyomi/compare/v1.46.1...v1.46.2) (2026-12-19)


### Bug Fixes

* **source:** accept a missing locale in the next parse_date import ([#81](https://github.com/BaconDroid/rakuyomi/issues/81)) ([a8788dc](https://github.com/BaconDroid/rakuyomi/commit/a8788dc038402e64180296d31f1ca2e800ba4b7e))

## [1.46.1](https://github.com/BaconDroid/rakuyomi/compare/v1.46.0...v1.46.1) (2026-12-19)


### Bug Fixes

* **source:** read the next result length without over-reading ([#82](https://github.com/BaconDroid/rakuyomi/issues/82)) ([6f1cba1](https://github.com/BaconDroid/rakuyomi/commit/6f1cba1c11e191bcd10d85d5749d15135dcb2050))

# [1.46.0](https://github.com/BaconDroid/rakuyomi/compare/v1.45.18...v1.46.0) (2026-12-18)


### Features

* **library:** mark the same chapter read across entries with an equal title ([#80](https://github.com/BaconDroid/rakuyomi/issues/80)) ([4b24fe0](https://github.com/BaconDroid/rakuyomi/commit/4b24fe0aa3b42dc528e6c651796e491b252bf9d6))

## [1.45.18](https://github.com/BaconDroid/rakuyomi/compare/v1.45.17...v1.45.18) (2026-12-17)


### Bug Fixes

* **chapters:** read the list order instead of assuming newest-first ([#77](https://github.com/BaconDroid/rakuyomi/issues/77)) ([c61bf40](https://github.com/BaconDroid/rakuyomi/commit/c61bf40bb5816fe895fef446ea3237e1662f4d8f))

## [1.45.17](https://github.com/BaconDroid/rakuyomi/compare/v1.45.16...v1.45.17) (2026-12-17)


### Bug Fixes

* **ci:** validate the checked path, and unmount the abandoned tmpfs on rollback ([#73](https://github.com/BaconDroid/rakuyomi/issues/73)) ([8fb718d](https://github.com/BaconDroid/rakuyomi/commit/8fb718dd210cc17f4cc005dfc7cf65450fbb3e23))
* **storage:** unmount the old tmpfs before mounting the new one ([#74](https://github.com/BaconDroid/rakuyomi/issues/74)) ([4cc5f93](https://github.com/BaconDroid/rakuyomi/commit/4cc5f9322b27b207b3c9c8219e0822e3b2c9cc3f))

## [1.45.16](https://github.com/BaconDroid/rakuyomi/compare/v1.45.15...v1.45.16) (2026-12-17)


### Bug Fixes

* **settings:** restore the path even when the rollback remount fails ([#71](https://github.com/BaconDroid/rakuyomi/issues/71)) ([0f1c9bf](https://github.com/BaconDroid/rakuyomi/commit/0f1c9bfbab598320e66b33e06dd25016c9947ff0))

## [1.45.15](https://github.com/BaconDroid/rakuyomi/compare/v1.45.14...v1.45.15) (2026-12-17)


### Bug Fixes

* **keiyoushi:** lead with the meaning instead of echoing JVM descriptors ([#67](https://github.com/BaconDroid/rakuyomi/issues/67)) ([fea51de](https://github.com/BaconDroid/rakuyomi/commit/fea51debc781f587836030c7cbb8cd9b94688192)), closes [#60](https://github.com/BaconDroid/rakuyomi/issues/60)
* **search:** ignore a second "Next page" tap while the page is loading ([#62](https://github.com/BaconDroid/rakuyomi/issues/62)) ([7e91bd5](https://github.com/BaconDroid/rakuyomi/commit/7e91bd5f8876e864d88fe17208d48d117dddc06b))
* **server:** take the storage lock before settings everywhere ([#66](https://github.com/BaconDroid/rakuyomi/issues/66)) ([fc08c61](https://github.com/BaconDroid/rakuyomi/commit/fc08c61231ed0229204faf32e0c6d003958541b4))
* **storage:** publish the downloads path only after the remount succeeds ([#65](https://github.com/BaconDroid/rakuyomi/issues/65)) ([e07b913](https://github.com/BaconDroid/rakuyomi/commit/e07b9133761aa26dece09f1776d7ee47b80d0f8a))

## [1.45.14](https://github.com/BaconDroid/rakuyomi/compare/v1.45.13...v1.45.14) (2026-12-17)


### Bug Fixes

* **storage:** give the non-Linux build a remount arm instead of cfg-ing half an expression ([#64](https://github.com/BaconDroid/rakuyomi/issues/64)) ([9883863](https://github.com/BaconDroid/rakuyomi/commit/9883863a8a0d0fcdb526d61463855e22dd0e0f9d))

## [1.45.13](https://github.com/BaconDroid/rakuyomi/compare/v1.45.12...v1.45.13) (2026-12-17)


### Bug Fixes

* **keiyoushi:** explain a resolution failure instead of echoing JVM descriptors ([#60](https://github.com/BaconDroid/rakuyomi/issues/60)) ([29fd750](https://github.com/BaconDroid/rakuyomi/commit/29fd750b993ecce82275bfac1a330bc6a47df6f3))

## [1.45.12](https://github.com/BaconDroid/rakuyomi/compare/v1.45.11...v1.45.12) (2026-12-16)


### Bug Fixes

* **settings:** apply the storage path before persisting it ([#59](https://github.com/BaconDroid/rakuyomi/issues/59)) ([daa4b9d](https://github.com/BaconDroid/rakuyomi/commit/daa4b9d5bc56f24d2579e9b84038dd5a3f76be02))

## [1.45.11](https://github.com/BaconDroid/rakuyomi/compare/v1.45.10...v1.45.11) (2026-12-16)


### Bug Fixes

* **storage:** share the downloads path so running jobs follow a path change ([#57](https://github.com/BaconDroid/rakuyomi/issues/57)) ([3790f4f](https://github.com/BaconDroid/rakuyomi/commit/3790f4fb3df3020554602f712835613f02e19257))

## [1.45.10](https://github.com/BaconDroid/rakuyomi/compare/v1.45.9...v1.45.10) (2026-12-16)


### Bug Fixes

* **frontend:** create the download job in the parent so cancel reaches it ([#55](https://github.com/BaconDroid/rakuyomi/issues/55)) ([f5adcef](https://github.com/BaconDroid/rakuyomi/commit/f5adcefc0939d15d8035b47dc9094c2fcf488145))

## [1.45.9](https://github.com/BaconDroid/rakuyomi/compare/v1.45.8...v1.45.9) (2026-12-16)


### Bug Fixes

* **frontend:** keep a stored false setting value on reopen ([#54](https://github.com/BaconDroid/rakuyomi/issues/54)) ([b911d6f](https://github.com/BaconDroid/rakuyomi/commit/b911d6f321f43b689331f7662c980a7b4e620d91))

## [1.45.8](https://github.com/BaconDroid/rakuyomi/compare/v1.45.7...v1.45.8) (2026-12-14)


### Bug Fixes

* **net:** return the HTTP status code instead of a store handle ([8cb70d9](https://github.com/BaconDroid/rakuyomi/commit/8cb70d9e7a246505576e54fd4b4971505b4e9ef7))

## [1.45.7](https://github.com/BaconDroid/rakuyomi/compare/v1.45.6...v1.45.7) (2026-12-11)


### Bug Fixes

* return to the previous folder after leaving the reader ([yuuki-kagura/rakuyomi#17](https://github.com/yuuki-kagura/rakuyomi/pull/17)) ([425f46c](https://github.com/BaconDroid/rakuyomi/commit/425f46c8a8f3a964e19e69eb4bede947186dd23b))


### Chores

* put the most used manga actions first in the long-press menu ([yuuki-kagura/rakuyomi#21](https://github.com/yuuki-kagura/rakuyomi/pull/21)) ([ac08826](https://github.com/BaconDroid/rakuyomi/commit/ac08826842a2486e2f2609e25732c07e507ac28b))

## [1.45.6](https://github.com/BaconDroid/rakuyomi/compare/v1.45.5...v1.45.6) (2026-11-22)


### Bug Fixes

* tolerate broken source lists and source files ([e1e33b4](https://github.com/BaconDroid/rakuyomi/commit/e1e33b4b559e55b35a668d04fda969e7d48477d4))

## [1.45.5](https://github.com/BaconDroid/rakuyomi/compare/v1.45.4...v1.45.5) (2026-11-19)


### Bug Fixes

* bring back the review fixes from the upstream recovery PR ([13e64c0](https://github.com/BaconDroid/rakuyomi/commit/13e64c0dfe41e1b99690d9bb4c8d800f728d1114)), closes [yuuki-kagura/rakuyomi#9](https://github.com/yuuki-kagura/rakuyomi/issues/9)
* **downloader:** accept form feed as an HTML tag boundary ([093056d](https://github.com/BaconDroid/rakuyomi/commit/093056d89dd9ee422b121c2190c34e5d859a51b7)), closes [yuuki-kagura/rakuyomi#6](https://github.com/yuuki-kagura/rakuyomi/issues/6)
* **reader:** guard and short-circuit the ReadHistory path comparison ([dc7354d](https://github.com/BaconDroid/rakuyomi/commit/dc7354d7fac18a58ae480f7402804ce4ddaccaab)), closes [yuuki-kagura/rakuyomi#5](https://github.com/yuuki-kagura/rakuyomi/issues/5)

## [1.45.4](https://github.com/BaconDroid/rakuyomi/compare/v1.45.3...v1.45.4) (2026-11-17)


### Bug Fixes

* address review findings on dead-backend recovery ([8d7dd01](https://github.com/BaconDroid/rakuyomi/commit/8d7dd01b02db21a14d16aea4eacbbd3818fed94c))
* gate cancel confirmation before dismissing and drop false worker recovery ([1d426c5](https://github.com/BaconDroid/rakuyomi/commit/1d426c5d0aaff927185c1bbe03352a38887792c2))
* harden backend recovery against PID reuse and local errors ([b0a27b4](https://github.com/BaconDroid/rakuyomi/commit/b0a27b4dabee780cafb6bc19ec82eb56f7988c6f))
* own the storage counter per directory and publish cancel before dismiss ([e48580f](https://github.com/BaconDroid/rakuyomi/commit/e48580f0795be75922f5ff22e57ad7e3e9c21ae4))
* recover backend state in the parent process ([c3a8384](https://github.com/BaconDroid/rakuyomi/commit/c3a83841ff7d302004253441588bd09b85a25ec8))
* recover from a silently dead backend and stop leaking temp files ([18e13aa](https://github.com/BaconDroid/rakuyomi/commit/18e13aa0e911b4f8c14e4de3407a8bec7f8b5900))
* replay only safe methods and drop the client-side socket unlink ([cd457a8](https://github.com/BaconDroid/rakuyomi/commit/cd457a81a41dc59cf967bdfccfe8cbd57ab116e2))
* require the plugin entry point before destructive cleanup ([78caa11](https://github.com/BaconDroid/rakuyomi/commit/78caa11a9969a8c913037f32404eeb25e9de436a))
* resolve plugin directory once before update renames it ([bbaebc9](https://github.com/BaconDroid/rakuyomi/commit/bbaebc987d907fdef207a680ea939113a9b3fcac))
* skip recovery after cancel and treat truncated HTTP as lost ([45c08ee](https://github.com/BaconDroid/rakuyomi/commit/45c08eeb01982ea6e098a4ec459d42d033eb6cde))
* stop replaying a failed task after backend recovery ([d002177](https://github.com/BaconDroid/rakuyomi/commit/d002177111f49cfb9e7371dccedb83272e310da2))

## [1.45.3](https://github.com/BaconDroid/rakuyomi/compare/v1.45.2...v1.45.3) (2026-11-07)


### Bug Fixes

* **security:** address CodeRabbit review findings ([3d860c9](https://github.com/BaconDroid/rakuyomi/commit/3d860c96457335d101df76eca0a9829fc13c6193))
* **security:** resolve open code scanning alerts ([e80a09c](https://github.com/BaconDroid/rakuyomi/commit/e80a09ca1e25d4e9f0d4d28863fe02656c8abf0d))

## [1.45.2](https://github.com/BaconDroid/rakuyomi/compare/v1.45.1...v1.45.2) (2026-11-07)


### Bug Fixes

* **download:** open the EPUB output read-write before patching its ZIP comment ([a27af1d](https://github.com/BaconDroid/rakuyomi/commit/a27af1ddcc69fcf12844fb336ec7f79dccfc1491))
* **download:** validate the ZIP end record before patching its comment ([2335267](https://github.com/BaconDroid/rakuyomi/commit/233526720f8989c6a0765870061483f6869cb8cb))

## [1.45.1](https://github.com/BaconDroid/rakuyomi/compare/v1.45.0...v1.45.1) (2026-11-06)


### Bug Fixes

* **bot:** bump hono and zod to their patched releases ([a39d0ee](https://github.com/BaconDroid/rakuyomi/commit/a39d0ee14b0ba41df1542db5df68ac1670aa079a))
* **deps:** move zip and pared to patched crates.io releases ([a2442c8](https://github.com/BaconDroid/rakuyomi/commit/a2442c8d94f1882e29a71a3bcf471772e5cc8ce0))
* **e2e:** raise pillow and pytest to their patched releases ([3ed50ed](https://github.com/BaconDroid/rakuyomi/commit/3ed50edda586d054e8fd9f30dc417942665ae72e))
* **e2e:** regenerate the lock against the patched versions ([017d353](https://github.com/BaconDroid/rakuyomi/commit/017d3539efa7431af44115223ec898497af8e755))

# [1.45.0](https://github.com/BaconDroid/rakuyomi/compare/v1.44.5...v1.45.0) (2026-11-06)


### Features

* **reading-status:** library filter, status picker and API ([979f5ad](https://github.com/BaconDroid/rakuyomi/commit/979f5adb4f0f69107929dddc654acf42ed4dd7e7))

## [1.44.5](https://github.com/BaconDroid/rakuyomi/compare/v1.44.4...v1.44.5) (2026-11-05)


### Bug Fixes

* **frontend:** keep the close button when the title bar is rebuilt ([f3524f5](https://github.com/BaconDroid/rakuyomi/commit/f3524f5b7c422a89ad7f7a211acebee6670fdf23))

## [1.44.4](https://github.com/BaconDroid/rakuyomi/compare/v1.44.3...v1.44.4) (2026-11-05)


### Bug Fixes

* **build:** replace the deleted epub-builder source with crates.io 0.8.3 ([a485e2a](https://github.com/BaconDroid/rakuyomi/commit/a485e2add33d17cd2f99b4bfc5c54b021d75cf5e))
* **cookie-bot:** address review findings on the Workers migration ([e75fed3](https://github.com/BaconDroid/rakuyomi/commit/e75fed3b1f6662115b32a3ea492e73c3c8871901))
* **downloader:** reject HTML bodies in the final CBZ guard and count retries ([366e2a2](https://github.com/BaconDroid/rakuyomi/commit/366e2a2a5673935277bc6a39f7f41cc9a3a649f4))
* **frontend:** measure the shutdown deadline with the monotonic clock ([bfa3a70](https://github.com/BaconDroid/rakuyomi/commit/bfa3a70708803164e85e6ec70c4ff8961fd4af3f))
* **library:** report no last_read timestamp for never-read manga ([f428e52](https://github.com/BaconDroid/rakuyomi/commit/f428e52938bd7e2326d80e81a0ca7ca9c6987510))
* preserve zero default for last_read_time in CTE ([338a8e3](https://github.com/BaconDroid/rakuyomi/commit/338a8e393e4892f5c648cd4fa677a01e001e56c4))
* remove bottom line from all titlebars ([3994f73](https://github.com/BaconDroid/rakuyomi/commit/3994f739b9b09ca7395c0d83b8eab6d28afb2e1a))
* remove unused DGENERIC_ICON_SIZE from AvailableSourcesListing ([a02a56a](https://github.com/BaconDroid/rakuyomi/commit/a02a56a5c0935e231b005026a51cd418dc094a91))
* restore idempotent guard in AvailableSourcesListing patchTitleBar ([5d743eb](https://github.com/BaconDroid/rakuyomi/commit/5d743eb92c712c9a153af04967c4e931ba8219ae))
* return NULL from CTE, COALESCE in SELECT ([d5447a0](https://github.com/BaconDroid/rakuyomi/commit/d5447a03aa10bd5bbbec258e44c1d724066debb6))
* **source:** reload an Aidoku source when its settings change ([98d16ad](https://github.com/BaconDroid/rakuyomi/commit/98d16ad64b4f5e183e99d9bf4e55e299a8fc56c1))
* **source:** replace an incomplete UTF-16 trailing byte with U+FFFD ([e0414ca](https://github.com/BaconDroid/rakuyomi/commit/e0414ca04553ff3e1df1f325e1d7786e34e9e272))
* **titlebar:** preserve bottom-line group in patched title bars ([0142d33](https://github.com/BaconDroid/rakuyomi/commit/0142d33433ec583902845f9c56080770d6fa801b))
* **titlebar:** restore close button, align button order and icons ([2c08652](https://github.com/BaconDroid/rakuyomi/commit/2c08652c1b20e65c3f7c7edfeed2080b62b9e51e))
* **tracking:** keep the post-link push from lowering tracker progress ([1030491](https://github.com/BaconDroid/rakuyomi/commit/10304911361721e2567630f0d8bba74f618affe1))
* **update:** check and download updates from this fork ([5308e9d](https://github.com/BaconDroid/rakuyomi/commit/5308e9dcc1e8453da5e7d865108edbbb13c33734))
* **update:** clean leftover downloads at startup and scope the retry cleanup ([ead9111](https://github.com/BaconDroid/rakuyomi/commit/ead911180e3bb743efbbee43172fdc5c72176909))

## [1.44.3](https://github.com/tachibana-shin/rakuyomi/compare/v1.44.2...v1.44.3) (2026-10-24)


### Bug Fixes

* mprove UnixServer:stop() with exit wait logic ([d539181](https://github.com/tachibana-shin/rakuyomi/commit/d53918143f9fd3139d98fb14ee034c38f8ebf817)), closes [#394](https://github.com/tachibana-shin/rakuyomi/issues/394)

## [1.44.2](https://github.com/tachibana-shin/rakuyomi/compare/v1.44.1...v1.44.2) (2026-10-23)


### Bug Fixes

* **epub:** generate valid XHTML chapter content ([#393](https://github.com/tachibana-shin/rakuyomi/issues/393)) ([a214f47](https://github.com/tachibana-shin/rakuyomi/commit/a214f47c24e7a696caef082d1d57120cc3157814))

## [1.44.1](https://github.com/tachibana-shin/rakuyomi/compare/v1.44.0...v1.44.1) (2026-10-19)


### Bug Fixes

* **tracking:** push local progress on link when ahead of tracker ([#381](https://github.com/tachibana-shin/rakuyomi/issues/381)) ([99d501d](https://github.com/tachibana-shin/rakuyomi/commit/99d501db7d164bdb9094dd01a6e44bb3246cc0ad))

# [1.44.0](https://github.com/tachibana-shin/rakuyomi/compare/v1.43.4...v1.44.0) (2026-10-19)


### Bug Fixes

* **build:** pin rquickjs to 0.12.2 so bindgen is enabled ([#386](https://github.com/tachibana-shin/rakuyomi/issues/386)) ([942c4ec](https://github.com/tachibana-shin/rakuyomi/commit/942c4ecc2eb53e2d6661b24fa83d381c967cb532))
* **reader:** only enforce recommended reader settings when opted in ([#388](https://github.com/tachibana-shin/rakuyomi/issues/388)) ([63c3dd9](https://github.com/tachibana-shin/rakuyomi/commit/63c3dd93e2c386f5ed71dd699f0f5b7fe26a3787)), closes [#378](https://github.com/tachibana-shin/rakuyomi/issues/378) [#379](https://github.com/tachibana-shin/rakuyomi/issues/379)
* **ui:** cap source language lists to keep menu post_text short ([#387](https://github.com/tachibana-shin/rakuyomi/issues/387)) ([0a90969](https://github.com/tachibana-shin/rakuyomi/commit/0a90969c44531dd82e79c77b2f2dccbf5905093e)), closes [#374](https://github.com/tachibana-shin/rakuyomi/issues/374)
* **update:** create update download temp file next to the plugin directory ([#390](https://github.com/tachibana-shin/rakuyomi/issues/390)) ([4ca2937](https://github.com/tachibana-shin/rakuyomi/commit/4ca29379dfb0eb44b7dab1cfcd24a0d675dae205)), closes [#362](https://github.com/tachibana-shin/rakuyomi/issues/362)


### Features

* **reader:** add configurable page overlap in continuous mode ([#389](https://github.com/tachibana-shin/rakuyomi/issues/389)) ([9f30a45](https://github.com/tachibana-shin/rakuyomi/commit/9f30a452d83de5a192b2e4f41d4d10d98bd01854)), closes [#376](https://github.com/tachibana-shin/rakuyomi/issues/376)

## [1.43.4](https://github.com/tachibana-shin/rakuyomi/compare/v1.43.3...v1.43.4) (2026-10-11)


### Performance Improvements

* **cookie-bot:** stop registering bot commands on every cold isolate ([30d8002](https://github.com/tachibana-shin/rakuyomi/commit/30d80029c0566587edc415dd23a57561d948a720))

## [1.43.3](https://github.com/tachibana-shin/rakuyomi/compare/v1.43.2...v1.43.3) (2026-10-10)


### Bug Fixes

* **cookie-bot:** migrate Telegram cookie bot from Deno Deploy to Cloudflare Workers ([#380](https://github.com/tachibana-shin/rakuyomi/issues/380)) ([9f50e82](https://github.com/tachibana-shin/rakuyomi/commit/9f50e825d901831a57338ca4db2d89d08d40d9b5))

## [1.43.2](https://github.com/tachibana-shin/rakuyomi/compare/v1.43.1...v1.43.2) (2026-10-07)


### Bug Fixes

* close button for available sources ([#377](https://github.com/tachibana-shin/rakuyomi/issues/377)) ([7a3ab6b](https://github.com/tachibana-shin/rakuyomi/commit/7a3ab6b0797ddc2d7da4dce0d9561086fded79f9))

## [1.43.1](https://github.com/tachibana-shin/rakuyomi/compare/v1.43.0...v1.43.1) (2026-10-07)


### Bug Fixes

* closing custom dialog ([#375](https://github.com/tachibana-shin/rakuyomi/issues/375)) ([e5c3b37](https://github.com/tachibana-shin/rakuyomi/commit/e5c3b37b94c53f93fe4c8575936f6fbfd78c307a))

# [1.43.0](https://github.com/tachibana-shin/rakuyomi/compare/v1.42.2...v1.43.0) (2026-10-06)


### Features

* add optional black manga reader background ([#1](https://github.com/tachibana-shin/rakuyomi/issues/1)) ([#372](https://github.com/tachibana-shin/rakuyomi/issues/372)) ([11f672b](https://github.com/tachibana-shin/rakuyomi/commit/11f672b4d9f484f1786ff2c853a03802782887ac))

## [1.42.2](https://github.com/tachibana-shin/rakuyomi/compare/v1.42.1...v1.42.2) (2026-09-30)


### Bug Fixes

* **source:** reload an Aidoku source when its settings change ([#371](https://github.com/tachibana-shin/rakuyomi/issues/371)) ([856eb06](https://github.com/tachibana-shin/rakuyomi/commit/856eb06fbab89703dbe767846921b920d7a9bb57))

## [1.42.1](https://github.com/tachibana-shin/rakuyomi/compare/v1.42.0...v1.42.1) (2026-09-29)


### Bug Fixes

* don't use `_` for space param ([e78e255](https://github.com/tachibana-shin/rakuyomi/commit/e78e255f03cfafadd7ac1037870c26ca0f452457))

# [1.42.0](https://github.com/tachibana-shin/rakuyomi/compare/v1.41.8...v1.42.0) (2026-09-23)


### Bug Fixes

* keep in-memory chapter last_read in sync on mark read/unread ([#348](https://github.com/tachibana-shin/rakuyomi/issues/348)) ([#357](https://github.com/tachibana-shin/rakuyomi/issues/357)) ([44ca5c9](https://github.com/tachibana-shin/rakuyomi/commit/44ca5c93167550badd08f0bda45900bd8f9c5a47))
* report error when no chapters are selected for download ([#356](https://github.com/tachibana-shin/rakuyomi/issues/356)) ([14040fe](https://github.com/tachibana-shin/rakuyomi/commit/14040fe6989a24eede59324a1212899ccaa48c95)), closes [#347](https://github.com/tachibana-shin/rakuyomi/issues/347) [#347](https://github.com/tachibana-shin/rakuyomi/issues/347) [#347](https://github.com/tachibana-shin/rakuyomi/issues/347)


### Features

* support downloading specific chapters and ranges ([#355](https://github.com/tachibana-shin/rakuyomi/issues/355)) ([3620d55](https://github.com/tachibana-shin/rakuyomi/commit/3620d559e5be2b54b4e593a9bafe3ff3c242fcf6)), closes [#344](https://github.com/tachibana-shin/rakuyomi/issues/344) [#344](https://github.com/tachibana-shin/rakuyomi/issues/344)

## [1.41.8](https://github.com/tachibana-shin/rakuyomi/compare/v1.41.7...v1.41.8) (2026-09-08)


### Bug Fixes

* **aidoku:** sync process_page_image on lazy boot ([#342](https://github.com/tachibana-shin/rakuyomi/issues/342)) ([82087f7](https://github.com/tachibana-shin/rakuyomi/commit/82087f74f42d88ebbb12b3df388df61f7c46874c))

## [1.41.7](https://github.com/tachibana-shin/rakuyomi/compare/v1.41.6...v1.41.7) (2026-09-08)


### Bug Fixes

* apply cookies.json to wasm image requests ([#338](https://github.com/tachibana-shin/rakuyomi/issues/338)) ([#340](https://github.com/tachibana-shin/rakuyomi/issues/340)) ([2dbcbbc](https://github.com/tachibana-shin/rakuyomi/commit/2dbcbbc78d2f1d0ce9543ac872c23f83cd985c5a))
* **ui:** reconnect to Wi-Fi before retrying source list fetch ([#334](https://github.com/tachibana-shin/rakuyomi/issues/334)) ([#341](https://github.com/tachibana-shin/rakuyomi/issues/341)) ([ccdeaac](https://github.com/tachibana-shin/rakuyomi/commit/ccdeaac140c7fbfb60ee89a17f99ac9e6a8a53bf))

## [1.41.6](https://github.com/tachibana-shin/rakuyomi/compare/v1.41.5...v1.41.6) (2026-09-05)


### Bug Fixes

* **html:** flatten nested element lists + MangaPlus blank images ([#336](https://github.com/tachibana-shin/rakuyomi/issues/336)) ([c46b1a8](https://github.com/tachibana-shin/rakuyomi/commit/c46b1a8e3ce3274584c0e8787da1d3b19c464b6a))

## [1.41.5](https://github.com/tachibana-shin/rakuyomi/compare/v1.41.4...v1.41.5) (2026-09-01)


### Bug Fixes

* **html:** return element children only ([#331](https://github.com/tachibana-shin/rakuyomi/issues/331)) ([2c14a75](https://github.com/tachibana-shin/rakuyomi/commit/2c14a75a53cf295b1bff6372c48fb05a900dfb7d))
* **suwayomi:** correct GraphQL queries against real Suwayomi schema ([#333](https://github.com/tachibana-shin/rakuyomi/issues/333)) ([20f2a5c](https://github.com/tachibana-shin/rakuyomi/commit/20f2a5cf6ea12fece419bfb6911d9649f08c7baf))
* title bar icon sizing + human-readable language names ([#329](https://github.com/tachibana-shin/rakuyomi/issues/329)) ([fa05f9f](https://github.com/tachibana-shin/rakuyomi/commit/fa05f9f0bd8b90f6f31abd546a6fa5f4a5ad2c23))

## [1.41.4](https://github.com/tachibana-shin/rakuyomi/compare/v1.41.3...v1.41.4) (2026-08-27)


### Bug Fixes

* **android:** register CbzDocument provider on Android too ([#327](https://github.com/tachibana-shin/rakuyomi/issues/327)) ([9b06ec2](https://github.com/tachibana-shin/rakuyomi/commit/9b06ec2d0cce4fa93e9f04c07e5b115a92f9fe84))
* mmap and munmap calls to use ffi.C ([8fd5a4d](https://github.com/tachibana-shin/rakuyomi/commit/8fd5a4d90af01e1ee9481bf1d60f4c367e360804))

## [1.41.3](https://github.com/tachibana-shin/rakuyomi/compare/v1.41.2...v1.41.3) (2026-08-26)


### Bug Fixes

* alias `@/types/constants` lnreader ([17cc35c](https://github.com/tachibana-shin/rakuyomi/commit/17cc35c270d359f9a47fd27818765c407da7ee84)), closes [#324](https://github.com/tachibana-shin/rakuyomi/issues/324)

## [1.41.2](https://github.com/tachibana-shin/rakuyomi/compare/v1.41.1...v1.41.2) (2026-08-24)


### Bug Fixes

* rebuild focused backend fixes ([#314](https://github.com/tachibana-shin/rakuyomi/issues/314)) ([bd3cad5](https://github.com/tachibana-shin/rakuyomi/commit/bd3cad5e6a268afa4336398e9ab3d737711b7fcb))

## [1.41.1](https://github.com/tachibana-shin/rakuyomi/compare/v1.41.0...v1.41.1) (2026-08-23)


### Bug Fixes

* disable stream mode ([11e7d37](https://github.com/tachibana-shin/rakuyomi/commit/11e7d37613ce462e66ea4e8d72f8c5f465138e88))


### Reverts

* remove streaming reader from main (still in development on feat/stream-read) ([92bb8df](https://github.com/tachibana-shin/rakuyomi/commit/92bb8df93c6a3155758d77be003b59e0c0fb50c8))

# [1.41.0](https://github.com/tachibana-shin/rakuyomi/compare/v1.40.3...v1.41.0) (2026-08-23)


### Features

* streaming chapter reader + dexvm protobuf support ([50e85a0](https://github.com/tachibana-shin/rakuyomi/commit/50e85a037fa1545a74058bede67c7941b044751d))

## [1.40.3](https://github.com/tachibana-shin/rakuyomi/compare/v1.40.2...v1.40.3) (2026-08-21)


### Bug Fixes

* crash when saving settings with a large tracker/chat id ([#317](https://github.com/tachibana-shin/rakuyomi/issues/317)) ([87a36bc](https://github.com/tachibana-shin/rakuyomi/commit/87a36bc803a6e003f1f17b290ebb503409d4c6c0)), closes [#316](https://github.com/tachibana-shin/rakuyomi/issues/316)
* record the SDK mode the Aidoku module actually booted as ([#311](https://github.com/tachibana-shin/rakuyomi/issues/311)) ([e2536a6](https://github.com/tachibana-shin/rakuyomi/commit/e2536a667eaed34abe59ada2ce117e31b98810c9)), closes [#304](https://github.com/tachibana-shin/rakuyomi/issues/304)
* search and library missing post text ([#308](https://github.com/tachibana-shin/rakuyomi/issues/308)) ([e79d298](https://github.com/tachibana-shin/rakuyomi/commit/e79d298043520b576d2fff27785e9351dd8c93dd))

## [1.40.2](https://github.com/tachibana-shin/rakuyomi/compare/v1.40.1...v1.40.2) (2026-08-19)


### Bug Fixes

* link kindle server binary fully static ([#303](https://github.com/tachibana-shin/rakuyomi/issues/303)) ([6413d14](https://github.com/tachibana-shin/rakuyomi/commit/6413d14427cebbef7e0c6cab9f6696ac83bb15f9))
* **release:** republish android plugin as a single rakuyomi-android.zip ([#302](https://github.com/tachibana-shin/rakuyomi/issues/302)) ([de4f3a4](https://github.com/tachibana-shin/rakuyomi/commit/de4f3a4c6bea8e5eccbf9e605cbc5486e0cdbdec)), closes [#296](https://github.com/tachibana-shin/rakuyomi/issues/296)

## [1.40.1](https://github.com/tachibana-shin/rakuyomi/compare/v1.40.0...v1.40.1) (2026-08-18)


### Bug Fixes

* condition for android build key in build-all.sh ([6e6e736](https://github.com/tachibana-shin/rakuyomi/commit/6e6e7369bf05638e09a3fc7decf2e488768d0c05))

# [1.40.0](https://github.com/tachibana-shin/rakuyomi/compare/v1.39.6...v1.40.0) (2026-08-18)


### Bug Fixes

* crash on tracking OAuth sign-in: Size.span.vertical_small does not exist ([#295](https://github.com/tachibana-shin/rakuyomi/issues/295)) ([5fcd0ee](https://github.com/tachibana-shin/rakuyomi/commit/5fcd0ee0e82ce7a1da14697fc1c08514c0631754))
* fetch CBZ metadata from the server instead of executing a binary ([#300](https://github.com/tachibana-shin/rakuyomi/issues/300)) ([35d4c35](https://github.com/tachibana-shin/rakuyomi/commit/35d4c358e3b030fc87aca5ace128156e8b798e11)), closes [#287](https://github.com/tachibana-shin/rakuyomi/issues/287)
* fix mangabaka tracking via API Key and OAuth2 ([#286](https://github.com/tachibana-shin/rakuyomi/issues/286)) ([0ad505e](https://github.com/tachibana-shin/rakuyomi/commit/0ad505ef83bc271a6502957fc87ee168c050fbb2))
* reconnect to Wi-Fi before retrying a failed chapter download ([#299](https://github.com/tachibana-shin/rakuyomi/issues/299)) ([97afb7c](https://github.com/tachibana-shin/rakuyomi/commit/97afb7cdd89534141a68e5397d0e87c33a9eb4a1)), closes [#277](https://github.com/tachibana-shin/rakuyomi/issues/277)
* **tracking:** include NSFW entries in MyAnimeList search ([#298](https://github.com/tachibana-shin/rakuyomi/issues/298)) ([212b082](https://github.com/tachibana-shin/rakuyomi/commit/212b08249f8e5f31ba42cb38c941b1145f46b0e3))


### Features

* support extension LNReader, Mangayomi (js, dart), Tachiyomi/Mihon ([#296](https://github.com/tachibana-shin/rakuyomi/issues/296)) ([a2d95f1](https://github.com/tachibana-shin/rakuyomi/commit/a2d95f1fb0184e90412f38c21a1e70cd04ab5656))

## [1.39.6](https://github.com/tachibana-shin/rakuyomi/compare/v1.39.5...v1.39.6) (2026-07-31)


### Bug Fixes

* migrate MyAnimeList requests to OAuth authentication and improve… ([#276](https://github.com/tachibana-shin/rakuyomi/issues/276)) ([2c0738f](https://github.com/tachibana-shin/rakuyomi/commit/2c0738f00d4ae2842c589acaf0fdff4993fe00ec))

## [1.39.5](https://github.com/tachibana-shin/rakuyomi/compare/v1.39.4...v1.39.5) (2026-07-26)


### Bug Fixes

* preserve hideTopClose state when opening playlist view ([#269](https://github.com/tachibana-shin/rakuyomi/issues/269)) ([67ba198](https://github.com/tachibana-shin/rakuyomi/commit/67ba1988ab0755731e050c7c78cd0e34d51e5787))

## [1.39.4](https://github.com/tachibana-shin/rakuyomi/compare/v1.39.3...v1.39.4) (2026-07-22)


### Performance Improvements

* add darwin support ([#266](https://github.com/tachibana-shin/rakuyomi/issues/266)) ([3b6cc3c](https://github.com/tachibana-shin/rakuyomi/commit/3b6cc3cde9250fc9aa89bf47e511f9949152b35d))

## [1.39.3](https://github.com/tachibana-shin/rakuyomi/compare/v1.39.2...v1.39.3) (2026-07-21)


### Bug Fixes

* use local tracking_value_definitions instead of global table in TrackingSettings ([b67a994](https://github.com/tachibana-shin/rakuyomi/commit/b67a994003a05aa516405ea9b5067044cf6c3c0d))

## [1.39.2](https://github.com/tachibana-shin/rakuyomi/compare/v1.39.1...v1.39.2) (2026-07-21)


### Bug Fixes

* use lowercase serialization for TrackingService and decouple instance tracking definitions in UI ([e0db2fb](https://github.com/tachibana-shin/rakuyomi/commit/e0db2fbb96d753565f65e733a67f31188a391aaf))

## [1.39.1](https://github.com/tachibana-shin/rakuyomi/compare/v1.39.0...v1.39.1) (2026-07-20)


### Bug Fixes

* ensure bridge URL is correctly constructed by trimming trailing slashes from server URL ([d9e6c8f](https://github.com/tachibana-shin/rakuyomi/commit/d9e6c8f272e2e2dc32aa479856206d540b056e89))

# [1.39.0](https://github.com/tachibana-shin/rakuyomi/compare/v1.38.0...v1.39.0) (2026-07-19)


### Bug Fixes

* settings UI and error-handling robustness ([#256](https://github.com/tachibana-shin/rakuyomi/issues/256)) ([cf71152](https://github.com/tachibana-shin/rakuyomi/commit/cf711523f29cd93b643c7b3f4964c2438e6b6528))
* use confirmText field name to match official Aidoku schema ([#255](https://github.com/tachibana-shin/rakuyomi/issues/255)) ([2fd439b](https://github.com/tachibana-shin/rakuyomi/commit/2fd439b5c7c8b7865df1489cb47c37dd031ce68b))


### Features

* downloaded-storage statistics (GET /storage-stats + Settings display) ([#257](https://github.com/tachibana-shin/rakuyomi/issues/257)) ([1bb515a](https://github.com/tachibana-shin/rakuyomi/commit/1bb515ac47fe95419e634410e713bd9780438263))
* implement manga tracking integration with AniList and MyAnimeList.... ([#260](https://github.com/tachibana-shin/rakuyomi/issues/260)) ([7b8cc3f](https://github.com/tachibana-shin/rakuyomi/commit/7b8cc3f9160bded632fc896f7c6270d414623f17))
* optional auto-delete of downloaded chapters ([#258](https://github.com/tachibana-shin/rakuyomi/issues/258)) ([81f2d1a](https://github.com/tachibana-shin/rakuyomi/commit/81f2d1a0eade873602532a708f3439f810f5d0fd))

# [1.38.0](https://github.com/tachibana-shin/rakuyomi/compare/v1.37.2...v1.38.0) (2026-07-15)


### Features

* add configurable chapter title format for ComicInfo.xml metadata ([#253](https://github.com/tachibana-shin/rakuyomi/issues/253)) ([ba56169](https://github.com/tachibana-shin/rakuyomi/commit/ba561696fb6db8173b557f2c085bb6df5fe7f42e))
* add top-zone tap/swipe to open KOReader native top bar across a… ([#252](https://github.com/tachibana-shin/rakuyomi/issues/252)) ([8432777](https://github.com/tachibana-shin/rakuyomi/commit/8432777878e1c477711af097bcee20d0c398fd26))

## [1.37.2](https://github.com/tachibana-shin/rakuyomi/compare/v1.37.1...v1.37.2) (2026-07-14)


### Performance Improvements

* add test cases to rust ([#248](https://github.com/tachibana-shin/rakuyomi/issues/248)) ([cecd3be](https://github.com/tachibana-shin/rakuyomi/commit/cecd3be2f65237cea0319f2ad54aa72038cde0a7))

## [1.37.1](https://github.com/tachibana-shin/rakuyomi/compare/v1.37.0...v1.37.1) (2026-07-14)


### Bug Fixes

* **tls:** use owned ClientConfig for use_preconfigured_tls and route … ([#246](https://github.com/tachibana-shin/rakuyomi/issues/246)) ([ac8c74a](https://github.com/tachibana-shin/rakuyomi/commit/ac8c74a0559feb3163203d90de5883e732491271))

# [1.37.0](https://github.com/tachibana-shin/rakuyomi/compare/v1.36.11...v1.37.0) (2026-07-13)


### Features

* add new js apis from aidoku-rs SDK ([#238](https://github.com/tachibana-shin/rakuyomi/issues/238)) ([09a972d](https://github.com/tachibana-shin/rakuyomi/commit/09a972d6c6942249b35a01c474580d22a774ff2e))
* implement Telegram bot for cookie management ([#233](https://github.com/tachibana-shin/rakuyomi/issues/233)) ([148a069](https://github.com/tachibana-shin/rakuyomi/commit/148a06930b1eb72476c07d830ac4f1f5ce82ed2a))
* **manga:** add per-manga viewer preference ([#241](https://github.com/tachibana-shin/rakuyomi/issues/241)) ([2553704](https://github.com/tachibana-shin/rakuyomi/commit/2553704bbc8bfbca868ecf9f2684e6091d463515))
* **proxy:** add global proxy support ([#239](https://github.com/tachibana-shin/rakuyomi/issues/239)) ([21a73ae](https://github.com/tachibana-shin/rakuyomi/commit/21a73aef5a65235f12f2a23839761fd1d380ab14))


### Performance Improvements

* **unix:** replace fork with posix_spawn ([#242](https://github.com/tachibana-shin/rakuyomi/issues/242)) ([cef20bc](https://github.com/tachibana-shin/rakuyomi/commit/cef20bc1af2b14af645b33dce301696788975ec0))

## [1.36.11](https://github.com/tachibana-shin/rakuyomi/compare/v1.36.10...v1.36.11) (2026-07-09)


### Bug Fixes

* correct property name for on_return_callback in MangaSearchResults.lua ([#229](https://github.com/tachibana-shin/rakuyomi/issues/229)) ([686d809](https://github.com/tachibana-shin/rakuyomi/commit/686d809d5dd9315925cfab79fad08ab22304e8ae))


### Performance Improvements

* implement navigation to specific manga and chapters via file metadata and refactor backend state management ([#231](https://github.com/tachibana-shin/rakuyomi/issues/231)) ([f33e750](https://github.com/tachibana-shin/rakuyomi/commit/f33e750ac94fa178473188ca85cb6415f13395e8))

## [1.36.10](https://github.com/tachibana-shin/rakuyomi/compare/v1.36.9...v1.36.10) (2026-07-09)


### Bug Fixes

* replace system TLS with manual rustls implementation for ce… ([#225](https://github.com/tachibana-shin/rakuyomi/issues/225)) ([f5a8bd2](https://github.com/tachibana-shin/rakuyomi/commit/f5a8bd24e30e2b2915f561ce9702af38d5a5a518))

## [1.36.9](https://github.com/tachibana-shin/rakuyomi/compare/v1.36.8...v1.36.9) (2026-07-07)


### Bug Fixes

* resolve race conditions by capturing chapter ID during preloadin… ([#218](https://github.com/tachibana-shin/rakuyomi/issues/218)) ([0eb10ff](https://github.com/tachibana-shin/rakuyomi/commit/0eb10ff52e0cb28e41748f12fc9f7923b3e8e33a))


### Performance Improvements

* revert fix fork because koreader fixed ([#221](https://github.com/tachibana-shin/rakuyomi/issues/221)) ([dcdb820](https://github.com/tachibana-shin/rakuyomi/commit/dcdb8201b7101e646ae92a4c612093585c4add19)), closes [#216](https://github.com/tachibana-shin/rakuyomi/issues/216)

## [1.36.8](https://github.com/tachibana-shin/rakuyomi/compare/v1.36.7...v1.36.8) (2026-07-07)


### Bug Fixes

* method call to use Shared namespace ([487e396](https://github.com/tachibana-shin/rakuyomi/commit/487e3967df880f884a10c4c3996387c5f8e59a43))

## [1.36.7](https://github.com/tachibana-shin/rakuyomi/compare/v1.36.6...v1.36.7) (2026-07-06)


### Performance Improvements

* update Rust dependencies, implement ZIP comment metadata for chapter origin, and enforce SQL query safety ([#219](https://github.com/tachibana-shin/rakuyomi/issues/219)) ([3f3b2f4](https://github.com/tachibana-shin/rakuyomi/commit/3f3b2f4b384ef61a473c87ae39d6236118566ba4))

## [1.36.6](https://github.com/tachibana-shin/rakuyomi/compare/v1.36.5...v1.36.6) (2026-07-03)


### Bug Fixes

* close_range file not found lua ([3886625](https://github.com/tachibana-shin/rakuyomi/commit/3886625127572e50a555c55a9fe1fb83beeda155))

## [1.36.5](https://github.com/tachibana-shin/rakuyomi/compare/v1.36.4...v1.36.5) (2026-07-02)


### Bug Fixes

* **platform:** close FDs in child processes ([#216](https://github.com/tachibana-shin/rakuyomi/issues/216)) ([f53c2f2](https://github.com/tachibana-shin/rakuyomi/commit/f53c2f2d6eaf1c75862be06ae269b7d9ad591cd0))

## [1.36.4](https://github.com/tachibana-shin/rakuyomi/compare/v1.36.3...v1.36.4) (2026-06-29)


### Performance Improvements

* maintain hideTopClose state when refreshing LibraryView after callbacks ([8b31fa9](https://github.com/tachibana-shin/rakuyomi/commit/8b31fa973094e43907fde394927008c943ca7f5f))

## [1.36.3](https://github.com/tachibana-shin/rakuyomi/compare/v1.36.2...v1.36.3) (2026-06-29)


### Performance Improvements

* add hideTopClose option to LibraryView and refactor backend initialization logic ([8d4337f](https://github.com/tachibana-shin/rakuyomi/commit/8d4337f9a2980c17be7b7f215298403091d42d8e))

## [1.36.2](https://github.com/tachibana-shin/rakuyomi/compare/v1.36.1...v1.36.2) (2026-06-28)


### Performance Improvements

* add file path support to chapters to enable direct access to preloaded content ([ff5c85b](https://github.com/tachibana-shin/rakuyomi/commit/ff5c85b288b59c9ee325be24d4a04e60ede420db))


### Reverts

* Revert "fix(manga-reader): apply file manager override to zen UI ([#198](https://github.com/tachibana-shin/rakuyomi/issues/198))" ([012fff7](https://github.com/tachibana-shin/rakuyomi/commit/012fff7ac4f1f31865330888f6f69ef05185b8d5))

## [1.36.1](https://github.com/tachibana-shin/rakuyomi/compare/v1.36.0...v1.36.1) (2026-06-27)


### Bug Fixes

* **l10n:** add update-trans Makefile target ([93eb38c](https://github.com/tachibana-shin/rakuyomi/commit/93eb38cb8f1a0203508f0f6cc7a5874b3cfb50cc))

# [1.36.0](https://github.com/tachibana-shin/rakuyomi/compare/v1.35.2...v1.36.0) (2026-06-27)


### Features

* Add backward navigation through chapters ([#212](https://github.com/tachibana-shin/rakuyomi/issues/212)) ([b22523e](https://github.com/tachibana-shin/rakuyomi/commit/b22523e30219ec373d560b5ded0d48fe653a3c6d))
* add configurable visibility settings for title and metadata in grid mode ([#211](https://github.com/tachibana-shin/rakuyomi/issues/211)) ([4b6cb10](https://github.com/tachibana-shin/rakuyomi/commit/4b6cb10206500b0ca1d2105999628cdc79ac23fa))
* add mode write to ram for protect emmc ([#213](https://github.com/tachibana-shin/rakuyomi/issues/213)) ([9d883a9](https://github.com/tachibana-shin/rakuyomi/commit/9d883a9f28527d8501b7176223d1e175357a6408))

## [1.35.2](https://github.com/tachibana-shin/rakuyomi/compare/v1.35.1...v1.35.2) (2026-06-25)


### Performance Improvements

* optimize server ([#210](https://github.com/tachibana-shin/rakuyomi/issues/210)) ([8917d5e](https://github.com/tachibana-shin/rakuyomi/commit/8917d5ee27ba7365d7cd7b09c32a2afab3e01805))

## [1.35.1](https://github.com/tachibana-shin/rakuyomi/compare/v1.35.0...v1.35.1) (2026-06-25)


### Bug Fixes

* callback assignment for zen home tab item ([#208](https://github.com/tachibana-shin/rakuyomi/issues/208)) ([4b6d1d0](https://github.com/tachibana-shin/rakuyomi/commit/4b6d1d0e253635e303c35f481dd7ace418539330))

# [1.35.0](https://github.com/tachibana-shin/rakuyomi/compare/v1.34.1...v1.35.0) (2026-06-19)


### Bug Fixes

* **manga-reader:** apply file manager override to zen UI ([#198](https://github.com/tachibana-shin/rakuyomi/issues/198)) ([215f224](https://github.com/tachibana-shin/rakuyomi/commit/215f2245d0487a37a9d697aee49ca676b2f73455))
* OTA update never shows the "Restart Now" dialog on old Kindles ([#187](https://github.com/tachibana-shin/rakuyomi/issues/187)) ([f38596e](https://github.com/tachibana-shin/rakuyomi/commit/f38596e81e6c38c87b2b4d427b7a69568de27160))


### Features

* **download:** add chapter download progress ([#197](https://github.com/tachibana-shin/rakuyomi/issues/197)) ([a61a2d9](https://github.com/tachibana-shin/rakuyomi/commit/a61a2d9d3d9d6939eb77c4869fe4b4830a513d5f))
* **logging:** add option to disable plugin logging ([#195](https://github.com/tachibana-shin/rakuyomi/issues/195)) ([161f44a](https://github.com/tachibana-shin/rakuyomi/commit/161f44a660c22070f2d74a5da23c10e17857543e))
* luacheck ([#199](https://github.com/tachibana-shin/rakuyomi/issues/199)) ([63b0412](https://github.com/tachibana-shin/rakuyomi/commit/63b041223cf7fbf249195e68736a374e44f756d7))
* **server:** add auto-stop server on rakuyomi close ([#196](https://github.com/tachibana-shin/rakuyomi/issues/196)) ([afd5d83](https://github.com/tachibana-shin/rakuyomi/commit/afd5d836acab5bfdfb0bf6be3032f95b047056d5))


### Performance Improvements

* **process:** Use FFI for binary execution ([#202](https://github.com/tachibana-shin/rakuyomi/issues/202)) ([98dd669](https://github.com/tachibana-shin/rakuyomi/commit/98dd669434197de37d4dbf2912f1ef402120f4dc))
