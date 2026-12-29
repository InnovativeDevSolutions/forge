# Web UI Framework

Forge screens are HTML pages shown in Arma's browser control (type 106). This
guide covers the shared parts that `forge_client_common` gives them: a small
JavaScript runtime, a bridge between the page and SQF, a page loader and a
build tool. For themes, islands and render timing see the
[common README](./README.md).

## Who uses what

| Screen | Runtime (`forge-webui.js`) | SQF bridge class | Built by `build:webui` |
| --- | --- | --- | --- |
| Bank, ATM, garage, org, mail, chat | Yes | Yes | Yes |
| Store, tablet home | Yes | No | Yes |
| CAD | Theme switch only, its pages use `window.mapUI` | Yes | Yes |
| Interaction menu, notifications, mission setup | For the theme only | No | No, `_site` is edited by hand |
| Phone | No, it has its own build (see its `ui/_site/README.md`) | No | No |

## Files

```text
arma/client/addons/common/
  ui/src/               source of the runtime and the site loader
  ui/_site/             built: forge-webui.js, forge-site-loader.js
  functions/
    fnc_initWebUIBridge.sqf   base classes for a screen's SQF bridge
    fnc_handleUIMessage.sqf   runs first for every message from a page

arma/client/addons/<addon>/
  ui/ui.config.mjs      what to build
  ui/src/               the page's source
  ui/_site/             built: index.html, <addon>-ui.js, <addon>-ui.css
  functions/
    fnc_openUI.sqf            opens the display and loads the page
    fnc_handleUIEvents.sqf    handles messages from the page
    fnc_initUIBridge.sqf      sends events to the page
```

Edit `ui/src`, never the built files in `_site`, then run this from the
repository root and commit both:

```sh
npm run build:webui
```

## The browser

- Pages run in the Chromium build inside Arma, not on a web server. Scripts,
  styles and images are read from the PBOs with `A3API.RequestFile` and
  `A3API.RequestTexture`.
- Displays open and close often, so a page starts from nothing each time and
  asks the game for its state.
- Players open these screens during play, so keep them small: no React or Vue.

## Page configuration

`ui.config.mjs` lists the sources in the order they are joined. The bank's,
shortened:

```js
export default {
    addonName: "bank",
    title: "FORGE Banking Console",
    logLabel: "Bank UI",
    outputDir: "_site",
    jsBundles: [
        {
            name: "Bank UI app",
            output: "bank-ui.js",
            sources: ["src/data.js", "src/bridge.js", "src/bootstrap.js"],
        },
    ],
    cssBundles: [
        {
            name: "Bank UI styles",
            output: "bank-ui.css",
            sources: ["src/styles.css"],
            theme: "light",
        },
    ],
    site: {
        styles: ["bank-ui.css"],
        commonScripts: ["forge-webui.js"],
        scripts: ["bank-ui.js"],
    },
};
```

The build writes an `index.html` that loads the files in `site` through the
site loader: styles, then common scripts, then the page's own scripts. With
`generateIndex: false` a page supplies its own HTML in `htmlTemplates`, as CAD
does.

## Runtime

Everything is on `window.ForgeWebUI`.

| Function | What it does |
| --- | --- |
| `createSignal(value)` | Returns `[get, set]`. Reading it inside a view or effect makes that re-run when it changes. |
| `computed(fn)` | A value worked out from signals. |
| `effect(fn)` | Runs `fn`, and again when a signal it read changes. |
| `batch(fn)` | Several changes, one update. |
| `h(tag, props, ...children)` | Creates an element. Give list rows a `key`. |
| `fragment(...children)`, `text(value)` | Elements without a parent, and a text node. |
| `mount(container, render, options)` | Shows a view and keeps it up to date. Returns a handle with `dispose()`. |
| `unmount(handle)` | Same as `handle.dispose()`. |
| `island(name, render, options)` | A section that updates on its own (see the common README). |
| `createApp({ name, root, setup })` | Runs `setup({ root, name, runtime })` once the page is ready, after `start()`. |
| `createBridge(options)` | The link to SQF, below. |
| `createHost()` | The A3API wrapper behind the bridge: `send`, `requestFile`, `requestTexture`. |
| `setTheme(theme)`, `getTheme()` | Light or dark. Called by the game. |

A mounted view is updated in place: elements that did not change are kept, so
they keep focus, typed text and scroll position.

```js
const { createApp, createSignal, h, mount } = window.ForgeWebUI;
const [getCount, setCount] = createSignal(0);

createApp({
    name: "example",
    root: "#app",
    setup({ root }) {
        mount(root, () =>
            h("button", { onClick: () => setCount(getCount() + 1) },
                `Clicked ${getCount()} times`));
    },
}).start();
```

## Messages between the page and SQF

Every message is `{ event, data }`. Names are `addon::action`, and a request
that changes something usually ends in `::request`: `bank::ready`,
`bank::hydrate`, `bank::deposit::request`.

### In the page

```js
const bridge = window.ForgeWebUI.createBridge({
    readyEvent: "bank::ready",
    closeEvent: "bank::close",
    globalName: "ForgeBridge",
});

bridge.on("bank::hydrate", (data) => store.hydrateFromPayload(data));
bridge.send("bank::deposit::request", { amount: 500 });
bridge.ready(); // once the page is mounted and listening
bridge.close();
```

`on` returns a function that removes the listener. `send` does not wait for an
answer: SQF replies with another event. Keep `globalName` as `ForgeBridge`,
which is the name the SQF side calls.

### In SQF

The `JSDialog` handler of every screen except the phone calls `handleUIMessage`
first, which sends the theme to a page that reports ready:

```sqf
_ctrl ctrlAddEventHandler ["JSDialog", {
    params ["_control", "_isConfirmDialog", "_message"];

    if ([_message, _control] call EFUNC(common,handleUIMessage)) exitWith {};

    [_control, _isConfirmDialog, _message] call FUNC(handleUIEvents);
}];

_ctrl ctrlWebBrowserAction ["LoadFile", QPATHTOF2(ui\_site\index.html)];
```

`fnc_handleUIEvents` reads `event` and `data` with `fromJSON` and switches on
the event name.

`fnc_initWebUIBridge` returns two base classes. `bridgeDeclaration` is
extended by each screen's bridge; `screenDeclaration` holds one open screen's
control, ready state and waiting events.

| Bridge method | What it does |
| --- | --- |
| `sendEvent [event, data, control]` | Sends an event. If the page is not open or not ready, it waits in a queue. `control` is optional. |
| `handleReady [control, data]` | Call it on the page's ready event. Marks the page ready and sends what is waiting. |
| `handleClose []` | Call it when the screen closes. Forgets the control and anything waiting. |
| `getActiveBrowserControl []` | The browser control in use. Screens override it to find their own. |
| `setActiveBrowserControl [control]` | Sets the control, usually while opening. |

```sqf
GVAR(BankUIBridge) call ["sendEvent", ["bank::hydrate", _payload]];
```

## Rules

- The page shows state and asks for changes. The server checks and makes them.
- Do not change shown money, items or members before the server answers.
- Keep feature code in the feature's addon. Only shared parts belong in
  `common`.
- Pass text that comes from the game as a child of `h()`, or escape it, before
  it goes into HTML.
- Every screen needs both themes: see "Themes" in the common README.

## Adding a screen

1. Copy the `ui` layout of a small addon such as `mail`, and write its
   `ui.config.mjs`. The build finds the file by itself.
2. Add `fnc_openUI`, `fnc_handleUIEvents` and `fnc_initUIBridge`.
3. For a tablet app, add an entry to `CfgForgeTablet` instead of a dialog (see
   the tablet addon's README).
4. Run `npm run build:webui` and commit the sources with the built files.
