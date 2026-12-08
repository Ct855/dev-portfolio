(() => {
	"use strict";

	const files = JSON.parse(document.getElementById("compressed-assets").textContent);
	const nativeFetch = globalThis.fetch.bind(globalThis);
	const assetUrls = new Map(Object.entries(files).map(([name, asset]) => [
		new URL(name, document.baseURI).pathname,
		asset,
	]));

	async function loadAsset(asset, options) {
		const parts = await Promise.all(asset.parts.map((path) => nativeFetch(new URL(path, document.baseURI), options)));
		if (parts.some((part) => !part.ok || !part.body)) {
			throw new Error("Game data could not be downloaded.");
		}

		const readers = parts.map((part) => part.body.getReader());
		let part = 0;
		const compressed = new ReadableStream({
			async pull(controller) {
				while (part < readers.length) {
					const { done, value } = await readers[part].read();
					if (!done) {
						controller.enqueue(value);
						return;
					}
					part += 1;
				}
				controller.close();
			},
			cancel(reason) {
				return Promise.allSettled(readers.slice(part).map((reader) => reader.cancel(reason)));
			},
		});
		return new Response(compressed.pipeThrough(new DecompressionStream("gzip")), {
			headers: {
				"Content-Type": asset.mime,
				"Content-Length": String(asset.length),
			},
		});
	}

	globalThis.fetch = (input, options) => {
		const url = new URL(input instanceof Request ? input.url : input, document.baseURI);
		const asset = url.origin === location.origin && assetUrls.get(url.pathname);
		return asset ? loadAsset(asset, options) : nativeFetch(input, options);
	};
})();
