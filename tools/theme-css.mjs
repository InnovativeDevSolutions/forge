import postcss from "postcss";

// Generates the other theme for a stylesheet written in one theme.
//
// Each Forge web page is styled in one theme (its `theme` in ui.config.mjs:
// "light" or "dark"). This PostCSS plugin copies every rule that sets a
// colour, scopes the copy to `:root[data-theme="<other>"]`, and converts its
// colours to the other theme: page and panel colours swap between light and
// dark, text swaps with them, and strong accent colours keep their hue with
// a lightness that reads on the new background. Shadows stay dark. In the
// dark theme the pages' brand blue becomes the launcher's gold (see toGold).
//
// The copy follows the rule it came from (inside the same @media), so state
// selectors and media queries keep working. Hand-written fixes go in the
// bundle's `themeOverrides` files, which the build adds after this output.

const COLOR_PATTERN =
    /#(?:[0-9a-fA-F]{8}|[0-9a-fA-F]{6}|[0-9a-fA-F]{4}|[0-9a-fA-F]{3})\b|rgba?\(\s*[^()]*\)|hsla?\(\s*[^()]*\)|\b(?:white|black)\b/g;

// Properties that can carry a colour.
const COLOR_PROP =
    /^(color|background(-color|-image)?|border(-(top|right|bottom|left))?(-color)?|outline(-color)?|box-shadow|text-shadow|fill|stroke|caret-color|text-decoration(-color)?|column-rule(-color)?)$/;

const clamp = (value, min = 0, max = 1) => Math.min(max, Math.max(min, value));

function parseNumber(token, scale) {
    const text = String(token).trim();
    if (text.endsWith("%")) {
        return (parseFloat(text) / 100) * scale;
    }
    return parseFloat(text);
}

// Returns { r, g, b, a } with r/g/b in 0..255, or null for anything else
// (variables, currentColor and so on are left alone).
function parseColor(text) {
    const value = text.trim().toLowerCase();
    if (value === "white") return { r: 255, g: 255, b: 255, a: 1 };
    if (value === "black") return { r: 0, g: 0, b: 0, a: 1 };

    if (value.startsWith("#")) {
        let hex = value.slice(1);
        if (hex.length === 3 || hex.length === 4) {
            hex = hex
                .split("")
                .map((char) => char + char)
                .join("");
        }
        const a = hex.length === 8 ? parseInt(hex.slice(6, 8), 16) / 255 : 1;
        return {
            r: parseInt(hex.slice(0, 2), 16),
            g: parseInt(hex.slice(2, 4), 16),
            b: parseInt(hex.slice(4, 6), 16),
            a,
        };
    }

    const match = value.match(/^(rgba?|hsla?)\((.*)\)$/);
    if (!match || match[2].includes("var(")) return null;

    const parts = match[2]
        .replace(/\s*\/\s*/, ",")
        .split(/\s*,\s*|\s+/)
        .filter(Boolean);
    if (parts.length < 3) return null;
    const alpha = parts.length > 3 ? clamp(parseNumber(parts[3], 1)) : 1;

    if (match[1].startsWith("rgb")) {
        return {
            r: clamp(parseNumber(parts[0], 255), 0, 255),
            g: clamp(parseNumber(parts[1], 255), 0, 255),
            b: clamp(parseNumber(parts[2], 255), 0, 255),
            a: alpha,
        };
    }

    const { r, g, b } = hslToRgb(
        ((parseFloat(parts[0]) % 360) + 360) % 360 / 360,
        clamp(parseNumber(parts[1], 1)),
        clamp(parseNumber(parts[2], 1)),
    );
    return { r, g, b, a: alpha };
}

function rgbToHsl({ r, g, b }) {
    const red = r / 255;
    const green = g / 255;
    const blue = b / 255;
    const max = Math.max(red, green, blue);
    const min = Math.min(red, green, blue);
    const l = (max + min) / 2;
    if (max === min) return { h: 0, s: 0, l };

    const d = max - min;
    const s = l > 0.5 ? d / (2 - max - min) : d / (max + min);
    let h;
    if (max === red) h = (green - blue) / d + (green < blue ? 6 : 0);
    else if (max === green) h = (blue - red) / d + 2;
    else h = (red - green) / d + 4;
    return { h: h / 6, s, l };
}

function hslToRgb(h, s, l) {
    if (s === 0) {
        const v = Math.round(l * 255);
        return { r: v, g: v, b: v };
    }
    const hue = (p, q, t) => {
        let x = t;
        if (x < 0) x += 1;
        if (x > 1) x -= 1;
        if (x < 1 / 6) return p + (q - p) * 6 * x;
        if (x < 1 / 2) return q;
        if (x < 2 / 3) return p + (q - p) * (2 / 3 - x) * 6;
        return p;
    };
    const q = l < 0.5 ? l * (1 + s) : l + s - l * s;
    const p = 2 * l - q;
    return {
        r: Math.round(hue(p, q, h + 1 / 3) * 255),
        g: Math.round(hue(p, q, h) * 255),
        b: Math.round(hue(p, q, h - 1 / 3) * 255),
    };
}

function formatColor({ r, g, b, a }) {
    const alpha = Math.round(a * 1000) / 1000;
    const rgb = [r, g, b].map((v) => Math.round(v)).join(", ");
    return alpha >= 1 ? `rgb(${rgb})` : `rgba(${rgb}, ${alpha})`;
}

// A strong colour (status, accent, brand) rather than a page, panel or text
// colour.
const isVivid = ({ s, l }) => s >= 0.35 && l >= 0.3 && l <= 0.75;

// Tailwind's zinc scale (50 to 950): the dark theme's neutrals.
const ZINC = [
    "#fafafa", "#f4f4f5", "#e4e4e7", "#d4d4d8", "#a1a1aa", "#71717a",
    "#52525b", "#3f3f46", "#27272a", "#18181b", "#09090b",
]
    .map((hex) => {
        const color = parseColor(hex);
        return { ...color, l: rgbToHsl(color).l };
    })
    .sort((a, b) => a.l - b.l);

// The zinc colour at lightness `l`, between the two nearest steps.
function zincAt(l) {
    const upper = ZINC.findIndex((step) => step.l >= l);
    if (upper <= 0) return ZINC[upper === 0 ? 0 : ZINC.length - 1];
    const a = ZINC[upper - 1];
    const b = ZINC[upper];
    const t = (l - a.l) / (b.l - a.l);
    const mix = (key) => a[key] + (b[key] - a[key]) * t;
    return { r: mix("r"), g: mix("g"), b: mix("b") };
}

// How much colour there is, 0 to 1, whatever the lightness.
const chroma = ({ r, g, b }) => (Math.max(r, g, b) - Math.min(r, g, b)) / 255;

// A pale status tint (red, green, amber panels) rather than paper. The
// pages' pale blues are their navy neutrals, and beige is their paper.
function isTint(color, hsl) {
    const c = chroma(color);
    const navyHue = hsl.h >= 195 / 360 && hsl.h <= 235 / 360;
    const beige = hsl.h >= 25 / 360 && hsl.h <= 55 / 360 && c < 0.06;
    return hsl.l > 0.75 && c >= 0.04 && !beige && !(navyHue && c < 0.11);
}

// The dark theme's accent, shared with the launcher and Host apps: Tailwind's
// amber 200, amber 100 for hovers, dark text on top of either, and a soft
// tint (amber 200 at 12% on zinc 900) for selected rows and pills.
const GOLD = { r: 253, g: 230, b: 138, a: 1 };
const GOLD_HOVER = { r: 254, g: 243, b: 199, a: 1 };
const GOLD_TINT = { r: 51, g: 49, b: 40, a: 1 };
const ON_GOLD = "rgb(24, 24, 27)";
const DISABLED_TEXT = "rgb(161, 161, 170)";

const isNavyHue = ({ h }) => h >= 195 / 360 && h <= 235 / 360;

// The pages' brand blue (#12365d, #275a8c), as opposed to their navy-grey
// text and lines.
function isBrand(color) {
    const hsl = rgbToHsl(color);
    return isNavyHue(hsl) && chroma(color) >= 0.27 && hsl.l < 0.6;
}

// Bars and overlays rather than controls: a dark fill here is chrome.
const CHROME_SELECTOR =
    /(^|[\s.-])(body|head|hd|header|footer-bar|toast|modal-actions|backdrop|scrim)$/;

// An app's own title bar. It matches the shared window title bar's dark
// colours in windowTitleBar.js: a gold title and a faint gold edge.
const TITLE_BAR_SELECTOR = /(^|[\s.-])(head|hd)$/;

// The dark theme's colour for a blue, by what it is used for, or null when
// it is not one of the brand's blues. `context` describes the rule:
// chrome (a bar or overlay), filled (light text on a dark fill) and hover.
function toGold(color, kind, context) {
    const hsl = rgbToHsl(color);
    if (!isNavyHue(hsl)) return null;

    const c = chroma(color);
    const brand = isBrand(color);
    const zinc = (l) => ({ ...zincAt(l), a: color.a });

    if (kind === "background") {
        // Bars become near-black zinc; overlays keep their opacity.
        if (context.chrome && hsl.l < 0.35) return zinc(hsl.l * 0.4);
        if (brand || (context.filled && c >= 0.15 && hsl.l < 0.5)) {
            if (color.a < 1) return { ...GOLD, a: color.a };
            return context.hover ? GOLD_HOVER : GOLD;
        }
        // The pale blue behind selected rows, pills and hovers.
        if (hsl.l > 0.75 && c >= 0.07) return { ...GOLD_TINT, a: color.a };
        return null;
    }

    if (kind === "border") {
        if (brand || (context.filled && c >= 0.15 && hsl.l < 0.5)) {
            if (context.chrome) return { ...GOLD, a: 0.22 };
            // The faintest lines only separate surfaces, so they stay grey.
            if (color.a < 0.2) return { ...zincAt(0.85), a: color.a * 1.6 };
            return { ...GOLD, a: color.a < 1 ? clamp(color.a * 1.2, 0, 0.6) : 1 };
        }
        return context.chrome || context.filled ? zinc(hsl.l) : null;
    }

    if (brand) return { ...GOLD, a: color.a };
    // Pale blue text sits on bars, which are now zinc.
    if (kind === "text" && hsl.l > 0.7 && c >= 0.02) return zinc(hsl.l);
    return null;
}

function toDark(color, isShadow, kind = "") {
    const isText = kind === "text";
    const hsl = rgbToHsl(color);
    if (isShadow) {
        return hsl.l < 0.5
            ? { r: 0, g: 0, b: 0, a: clamp(color.a * 2.2 + 0.06, 0, 0.6) }
            : { ...color, a: color.a * 0.3 };
    }
    // Faint lines need more weight on a dark page to separate surfaces.
    if (kind === "border" && color.a < 1) {
        color = { ...color, a: clamp(color.a * 1.6, 0, 0.5) };
    }
    if (isVivid(hsl)) {
        // Dark accents lighten to read on a dark page; bright ones stay.
        const l = clamp(Math.max(hsl.l, 0.3 + 0.5 * (1 - hsl.l)), 0.45, 0.75);
        return { ...hslToRgb(hsl.h, Math.min(hsl.s, 0.85), l), a: color.a };
    }
    // Pale tints become deep, darks become light. Text keeps to the light
    // end (zinc 200 to 400), so muted text still reads on zinc 900.
    let l =
        isText && hsl.l < 0.75
            ? clamp(0.62 + 0.34 * (1 - hsl.l / 0.7), 0.6, 0.96)
            : clamp(0.94 - 0.84 * hsl.l);
    // Page and card backgrounds keep their order instead of inverting: in
    // the light theme a white card sits on off-white paper, and in the dark
    // one a raised card is lighter than the page (zinc 950 page, 900 panels,
    // 800 cards), as dark UIs show depth.
    if (kind === "background" && hsl.l >= 0.88) {
        l = 0.035 + (hsl.l - 0.88) * 1.1;
    }
    // Neutrals (paper, greys, navy text and lines) land on zinc. Status
    // tints keep a little of their hue.
    if (!isTint(color, hsl)) {
        return { ...zincAt(l), a: color.a };
    }
    let s = hsl.s;
    if (hsl.l > 0.75) s *= hsl.s < 0.3 ? 0.2 : 0.45;
    else if (hsl.l < 0.3) s *= 0.45;
    return { ...hslToRgb(hsl.h, s, l), a: color.a };
}

function toLight(color, isShadow) {
    const hsl = rgbToHsl(color);
    if (isShadow) {
        return hsl.l < 0.5
            ? { r: 15, g: 23, b: 42, a: clamp(color.a * 0.35, 0.04, 0.22) }
            : { ...color, a: color.a };
    }
    if (isVivid(hsl)) {
        // Bright accents darken to read on a light page; dark ones stay.
        const l = clamp(Math.min(hsl.l, 1 - (hsl.l - 0.3) / 0.5), 0.3, 0.55);
        return { ...hslToRgb(hsl.h, hsl.s, l), a: color.a };
    }
    const l = clamp((0.94 - hsl.l) / 0.84);
    const s = hsl.l < 0.25 ? hsl.s * 0.6 : hsl.s;
    return { ...hslToRgb(hsl.h, s, l), a: color.a };
}

// Colours that already suit both themes, in a light-written page: dark
// backgrounds are deliberate chrome (title bars, wallpapers), and near-white
// text only ever sits on such chrome or on a filled control.
function keepsColor(color, prop, target) {
    if (target !== "dark") return false;
    const { l } = rgbToHsl(color);
    // Light text in a light page can only be on dark chrome (a footer bar,
    // a title bar or a filled button), so it stays light.
    if (/^(color|fill|stroke|caret-color)$/.test(prop)) return l > 0.7;
    if (/^background/.test(prop)) return l < 0.35;
    return false;
}

function colorKind(prop) {
    if (/^(color|fill|stroke|caret-color)$/.test(prop)) return "text";
    if (/^background/.test(prop)) return "background";
    if (/^(border|outline|column-rule)/.test(prop)) return "border";
    return "";
}

export function convertValue(value, target, isShadow = false, prop = "", context = {}) {
    let changed = false;
    const converted = value.replace(COLOR_PATTERN, (token) => {
        const color = parseColor(token);
        if (!color) return token;
        if (target === "dark" && !isShadow) {
            const gold = toGold(color, colorKind(prop), context);
            if (gold) {
                changed = true;
                return formatColor(gold);
            }
        }
        if (context.kept || keepsColor(color, prop, target)) return token;
        changed = true;
        return formatColor(
            target === "dark"
                ? toDark(color, isShadow, colorKind(prop))
                : toLight(color, isShadow),
        );
    });
    return changed ? converted : null;
}

function scopeSelector(selector, target) {
    const attribute = `[data-theme="${target}"]`;
    const trimmed = selector.trim();
    const rootMatch = trimmed.match(/^(:root|html)(?![\w-])/);
    if (rootMatch) {
        return rootMatch[1] + attribute + trimmed.slice(rootMatch[1].length);
    }
    return `:root${attribute} ${trimmed}`;
}

const postcssDecl = (prop, value) => postcss.decl({ prop, value });

function insideKeyframes(node) {
    for (let parent = node.parent; parent; parent = parent.parent) {
        if (parent.type === "atrule" && /keyframes$/i.test(parent.name)) {
            return true;
        }
    }
    return false;
}

// The selector without its states (:hover, :disabled, :not(...)), so a
// button's hover rule is matched with the button's own rule.
const selectorStem = (selector) =>
    selector
        .replace(/:not\([^)]*\)/g, "")
        .replace(/::?[a-z-]+(\([^)]*\))?/gi, "")
        .trim();

// A filled control: text in the base theme's opposite (white text on a dark
// button in a light theme). It already suits both themes, so its colours,
// and those of its state rules, are kept.
function isFilledControl(rule, base) {
    let filled = false;
    rule.each((node) => {
        if (node.type !== "decl" || node.prop !== "color") return;
        const color = parseColor(node.value);
        if (!color) return;
        const { l } = rgbToHsl(color);
        if (base === "light" ? l > 0.9 : l < 0.15) filled = true;
    });
    return filled;
}

// PostCSS plugin. `base` is the theme the sources are written in.
// `context` holds the parsed stylesheets of the same app, so a variable
// defined in one bundle and used in another is classified by all its uses.
// Colour declarations with nothing to convert (a variable, transparent,
// none, a kept colour) are still copied, so the scoped rules keep the original cascade
// order: `.bank-shell.is-atm { background: transparent }` must still beat the
// scoped copy of `.bank-shell { background: ... }`.
// Kept colours (light text on chrome) are copied too, for the same reason.
function copiesAsIs(node) {
    return COLOR_PROP.test(node.prop);
}

export function forgeTheme({ base, context = [] }) {
    const target = base === "dark" ? "light" : "dark";

    return {
        postcssPlugin: "forge-theme",
        OnceExit(root) {
            const rules = [];
            root.walkRules((rule) => {
                if (!insideKeyframes(rule)) rules.push(rule);
            });

            // How each custom property is used: "background" or "color" when
            // every use is of that kind, so the keep rules apply to it too.
            const varUses = new Map();
            const allRoots = [root, ...context];
            const walkAll = (callback) => allRoots.forEach((r) => r.walkDecls(callback));
            walkAll((decl) => {
                const kind = /^background/.test(decl.prop)
                    ? "background"
                    : /^(color|fill|stroke|caret-color)$/.test(decl.prop)
                      ? "color"
                      : /^(border|outline)/.test(decl.prop)
                        ? "border"
                        : decl.prop.startsWith("--")
                          ? null
                          : "other";
                if (!kind) return;
                for (const match of decl.value.matchAll(/var\(\s*(--[\w-]+)/g)) {
                    const uses = varUses.get(match[1]) || new Set();
                    uses.add(kind);
                    varUses.set(match[1], uses);
                }
            });
            // Chrome variables: a dark colour used for backgrounds (title
            // bars, buttons) and also for other things (accent text, borders).
            // They keep their value; their other uses get the converted
            // colour written in place of the variable.
            const varValues = new Map();
            walkAll((decl) => {
                if (decl.prop.startsWith("--") && !varValues.has(decl.prop)) {
                    varValues.set(decl.prop, decl.value.trim());
                }
            });
            const chromeVars = new Set();
            if (target === "dark") {
                varUses.forEach((uses, name) => {
                    const color = parseColor(varValues.get(name) || "");
                    if (uses.has("background") && uses.size > 1 && color && rgbToHsl(color).l < 0.35) {
                        chromeVars.add(name);
                    }
                });
            }
            // Brand variables are used for bars, buttons and text alike, which
            // the dark theme colours differently. Each use gets its own colour
            // in place of the variable, and the variable itself becomes gold.
            const brandVars = new Set();
            if (target === "dark") {
                varValues.forEach((value, name) => {
                    const color = parseColor(value);
                    if (color && color.a === 1 && isBrand(color)) {
                        brandVars.add(name);
                        chromeVars.delete(name);
                    }
                });
            }
            const propKind = (prop) => {
                if (!prop.startsWith("--")) return prop;
                if (brandVars.has(prop)) return "color";
                if (chromeVars.has(prop)) return "background";
                const uses = varUses.get(prop);
                return uses && uses.size === 1 ? [...uses][0] : prop;
            };
            const inlineChrome = (decl) => {
                const isBackground = /^background/.test(decl.prop);
                return decl.value.replace(/var\(\s*(--[\w-]+)\s*\)/g, (token, name) =>
                    brandVars.has(name) || (!isBackground && chromeVars.has(name))
                        ? varValues.get(name)
                        : token,
                );
            };

            // Controls whose fill turned gold, so their other states get text
            // that reads.
            const goldStems = new Set();
            const isGoldFill = (declaration) =>
                /^background(-color)?$/.test(declaration.prop) &&
                [GOLD, GOLD_HOVER].some((gold) => declaration.value === formatColor(gold));

            const keptStems = new Set();
            rules.forEach((rule) => {
                if (isFilledControl(rule, base)) {
                    rule.selectors.forEach((s) => keptStems.add(selectorStem(s)));
                }
            });

            rules.forEach((rule) => {
                // Kept rules are still copied, unchanged, so the scoped copies
                // of more general rules (.btn) do not outrank them (.btn.is-primary).
                const kept = rule.selectors.every((s) => keptStems.has(selectorStem(s)));
                const context = {
                    kept,
                    filled: kept,
                    chrome: rule.selectors.every((s) => CHROME_SELECTOR.test(selectorStem(s))),
                    hover: rule.selectors.every((s) => /:hover/.test(s)),
                };
                const declarations = [];
                rule.each((node) => {
                    if (node.type !== "decl") return;
                    const isShadow =
                        /shadow/i.test(node.prop) || /drop-shadow\(/i.test(node.value);
                    const value = convertValue(
                        inlineChrome(node),
                        target,
                        isShadow,
                        propKind(node.prop),
                        context,
                    );
                    if (value !== null) {
                        declarations.push(
                            node.clone({ value, important: node.important }),
                        );
                    } else if (
                        copiesAsIs(node) ||
                        (kept &&
                            (convertValue(node.value, target) !== null ||
                                /var\(/.test(node.value)))
                    ) {
                        // Copied as is, so the scoped rules keep the
                        // original cascade order.
                        declarations.push(node.clone());
                    }
                });

                // Text on a gold fill is dark, whatever it was on the blue.
                const stems = rule.selectors.map(selectorStem);
                const textColor = declarations.find((d) => d.prop === "color");
                const fill = declarations.find((d) => /^background/.test(d.prop));
                if (declarations.some(isGoldFill)) {
                    stems.forEach((stem) => goldStems.add(stem));
                    if (textColor) textColor.value = ON_GOLD;
                    else declarations.push(postcssDecl("color", ON_GOLD));
                } else if (fill && !textColor && stems.every((stem) => goldStems.has(stem))) {
                    declarations.push(postcssDecl("color", DISABLED_TEXT));
                }
                if (
                    target === "dark" &&
                    fill &&
                    textColor &&
                    stems.every((stem) => TITLE_BAR_SELECTOR.test(stem))
                ) {
                    fill.value = "#09090b";
                    textColor.value = formatColor(GOLD);
                    declarations.push(
                        postcssDecl(
                            "box-shadow",
                            `inset 0 -1px 0 ${formatColor({ ...GOLD, a: 0.22 })}`,
                        ),
                    );
                }
                if (!declarations.length) return;

                const themed = rule.clone({
                    selectors: rule.selectors.map((s) => scopeSelector(s, target)),
                });
                themed.removeAll();
                declarations.forEach((declaration) => themed.append(declaration));
                rule.after(themed);
            });
        },
    };
}
forgeTheme.postcss = true;
