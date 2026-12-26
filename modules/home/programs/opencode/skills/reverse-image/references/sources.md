# Sources

## Browser smoke test, 2026-12-26 (this machine, Playwright MCP, 1x1 test PNG)

- Bing Images visual search: upload accepted and processed ("Unable to process this search" for the contentless test image), no captcha.
- Google Lens: upload accepted, search URL generated, then `/sorry` HTTP 429 unusual-traffic page with reCAPTCHA on this exit IP.
- Yandex Images: `ERR_CONNECTION_CLOSED` on navigate from this network.
- TinEye: Cloudflare "Just a moment" challenge (HTTP 403) in headless Chromium.

## No-card API option, not bundled

- SerpApi Google Lens API pricing page: https://serpapi.com/pricing — a secondary comparison (apiserpent.com, 2026-06) lists a free tier around 250 searches/month without a card; unverified on the vendor page itself. No script is bundled for it; add one only if the user registers and asks.

## Google Cloud Vision (optional path in the skill, needs billing on the user's project)

- Cloud Vision setup (project, billing on, enable Vision API): https://docs.cloud.google.com/vision/docs/setup
- Web detection request/response shape (`WEB_DETECTION`, `images:annotate`): https://docs.cloud.google.com/vision/docs/detecting-web
- API key authentication for `images:annotate`: https://docs.cloud.google.com/vision/product-search/docs/auth
- Pricing (Web Detection: first 1,000/month free, then $3.50 per 1,000): https://cloud.google.com/vision/pricing
- Bing Search APIs retirement, 2025-08-11 (including Visual Search API): https://learn.microsoft.com/en-us/lifecycle/announcements/bing-search-api-retirement
- Reverse image engines compared (Lens/TinEye/Yandex, oldest-copy verification): https://www.debunk.org/explained/how-to-reverse-image-search
- Face search vs reverse image search, false positives, GDPR/AI Act limits: https://osint-ui.com/en/blog/face-search-engines
- Face search tools compared (PimEyes, FaceCheck ID, Lenso.ai, Search4Faces): https://footprintiq.app/best-face-search-tools
- Photo geolocation workflow (EXIF, clues, maps, sun/shadow check): https://osint-ui.com/en/blog/osint-geolocation-photos
