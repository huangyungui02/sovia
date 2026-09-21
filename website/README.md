# Sovia Website

The product landing page for Sovia, built with Astro, GSAP, and CSS.

## Commands

```sh
pnpm install
pnpm dev
pnpm build
pnpm preview
pnpm run deploy
```

The production build is written to `dist/`.

`pnpm run deploy` builds the site and deploys `dist/` to Cloudflare Workers Static
Assets. Deployment settings and the `sovia.echoversa.com` custom domain are
defined in `wrangler.jsonc`. Run `pnpm exec wrangler login` first when the local
Cloudflare session is not authenticated.
