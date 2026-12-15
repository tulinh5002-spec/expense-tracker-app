{{flutter_js}}
{{flutter_build_config}}

// Keep the entry script out of the previous release's one-hour browser cache.
for (const build of _flutter.buildConfig.builds) {
  if (build.mainJsPath) build.mainJsPath += '?v=40788-14';
}
_flutter.loader.load({
  serviceWorkerSettings: {
    serviceWorkerVersion: {{flutter_service_worker_version}}
  }
});
