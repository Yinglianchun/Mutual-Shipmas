{{flutter_js}}
{{flutter_build_config}}
// CanvasKit's JS and WASM must come from the same Flutter engine, even on a warm start.
const engineRevision = _flutter.buildConfig.engineRevision;
_flutter.loader.load({config:{canvasKitBaseUrl:'/canvaskit/v-' + engineRevision + '/'}});
