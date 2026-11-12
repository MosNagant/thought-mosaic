# Local OCR dependencies

Bundled for browser-side processing. Images are never uploaded to a recognition service.

- [Tesseract.js 7.0.0](https://github.com/naptha/tesseract.js/tree/v7.0.0), Apache-2.0; see `tesseract.js-LICENSE`.
- [Tesseract.js-core 7.0.0](https://www.npmjs.com/package/tesseract.js-core/v/7.0.0), Apache-2.0; see `tesseract.js-core-LICENSE`. The matching major is intentional; the registry latest tag may point to 6.1.2.
- English and Simplified Chinese trained data from [naptha/tessdata, 4.0.0_best_int](https://github.com/naptha/tessdata/tree/gh-pages/4.0.0_best_int), Apache-2.0.

Assets are served from the site's own origin. Core selects the supported WebAssembly/SIMD variant at runtime.
