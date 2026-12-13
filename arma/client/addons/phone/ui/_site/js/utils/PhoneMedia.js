/** @format */

const PhoneMedia = (() => {
    const addonRoot = 'forge\\forge_client\\addons\\phone\\ui\\_site\\';
    const cache = new Map();

    /** Game path of an image's .png source, e.g. imagePath('images', 'bg', 'x.png'). */
    function imagePath(...parts) {
        return `${addonRoot}${parts.join('\\')}`;
    }

    // The game loads the .paa made from each .png (see README "Images").
    function texturePath(path) {
        return String(path || '').replace(/\.png$/i, '.paa');
    }

    // Largest width to load (RequestTexture picks the mipmap from it):
    // wallpapers are 512x1024, icons 128x128.
    function textureSize(path) {
        return /\\bg\\/i.test(path) ? 1024 : 128;
    }

    // Outside the game the page is served from _site, so use the .png.
    function toBrowserPath(path) {
        return String(path || '')
            .replace(addonRoot, '')
            .replace(/\\/g, '/');
    }

    /**
     * Loads an image: in game as a data URL from A3API.RequestTexture (the
     * .paa texture), in a browser as the .png file. Each image is requested
     * once, even when several icons ask for it at the same time.
     */
    function loadImage(path) {
        if (cache.has(path)) {
            return cache.get(path);
        }

        let request;
        if (typeof A3API !== 'undefined' && A3API.RequestTexture) {
            request = Promise.resolve()
                .then(() => A3API.RequestTexture(texturePath(path), textureSize(path)))
                .then((dataUrl) => {
                    if (typeof dataUrl !== 'string' || !dataUrl.startsWith('data:')) {
                        throw new Error(`No texture for ${texturePath(path)}`);
                    }
                    return dataUrl;
                });
        } else {
            request = Promise.resolve(toBrowserPath(path));
        }

        // Forget a failed request so the next call can try again.
        request = request.catch((error) => {
            cache.delete(path);
            console.warn('[Phone] Image failed to load.', error);
            throw error;
        });
        cache.set(path, request);
        return request;
    }

    return {
        imagePath,
        loadImage
    };
})();
