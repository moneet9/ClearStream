# ClearStream dashboard

## Local development

```sh
cp .env.example .env.local
npm install
npm run dev
```

With `VITE_USE_MOCK=true`, the dashboard uses generated in-browser data and makes no API requests. Set it to `false` and provide `VITE_API_BASE_URL` to connect to a ClearStream API. The four client routes are `/`, `/market`, `/audit`, and `/lab`.

## Production build

```sh
npm run build
```

The AWS CodeBuild artifact includes `web/dist`, the CodeDeploy AppSpec, and its deployment hooks. The EC2 target must be Amazon Linux 2023 with CodeDeploy installed and inbound HTTP enabled by its security group. Nginx serves the single-page app and proxies `/api/` to the backend on port 8080.
