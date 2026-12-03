{{flutter_js}}
{{flutter_build_config}}

async function startCalculator() {
  if ('serviceWorker' in navigator) {
    try {
      // Start loading assets after activation so the first visit can cache them.
      await Promise.race([
        navigator.serviceWorker.register('service_worker.js')
          .then(() => navigator.serviceWorker.ready)
          .then(() => {
            if (navigator.serviceWorker.controller) return;
            return new Promise((resolve) => navigator.serviceWorker.addEventListener(
              'controllerchange', resolve, { once: true },
            ));
          }),
        new Promise((resolve) => setTimeout(resolve, 3000)),
      ]);
    } catch (_) {
      // Calculator startup remains available when service workers are blocked.
    }
  }
  const config = { canvasKitBaseUrl: 'canvaskit/' };
  await _flutter.loader.load({
    config,
    onEntrypointLoaded: async (engineInitializer) => {
      try {
        const appRunner = await engineInitializer.initializeEngine(config);
        await appRunner.runApp();
      } catch (error) {
        reportStartupError(error);
      }
    },
  });
}

function reportStartupError(error) {
  console.error('Calculator startup failed', error);
  window.dispatchEvent(new Event('pcalc-startup-error'));
}

startCalculator().catch(reportStartupError);
