param([string]$Destination = $env:TEMP)
$ErrorActionPreference = 'Stop'
Push-Location (Split-Path -Parent $PSScriptRoot)
try {
  $revision = git rev-parse --short HEAD
  $archive = Join-Path $Destination "mutual-$revision.tar.gz"
  $files = @(
    'ops/Dockerfile', 'ops/compose.yaml', 'ops/mutual.nginx', '.dockerignore',
    'package.json', 'package-lock.json', 'server.js', 'accounts.js', 'sign-in.html', 'preview.html',
    'auth.js', 'oauth.js', 'oauth.html', 'social.js', 'group-rooms.js', 'guests.js', 'guest-scene.js', 'mcp-tools.js', 'mcp-http.js',
    'client/build/web/assets', 'client/build/web/canvaskit',
    'client/build/web/icons', 'client/build/web/favicon.ico', 'client/build/web/manifest.json',
    'world.js', 'world-sources.js', 'world-follow.js', 'world-search.js', 'world-discovery.js',
    'news-sources.js', 'news-store.js', 'news-images.js',
    'client/build/web/sounds', 'client/build/web/guest-art', 'client/build/web/town',
    'client/build/web/index.html', 'client/build/web/version.json',
    'client/build/web/main.dart.js', 'client/build/web/flutter.js',
    'client/build/web/flutter_bootstrap.js', 'client/build/web/flutter_service_worker.js'
  )
  tar.exe -czf $archive @files
  if ($LASTEXITCODE -ne 0) { throw 'Failed to package Mutual' }
  Get-Item -LiteralPath $archive
} finally {
  Pop-Location
}
