// In-place DOM updates for ForgeWebUI.mount.
//
// A render builds a fresh tree with h(). Instead of swapping the whole tree
// in, morph walks it next to the tree already on the page and changes only
// what differs: text, attributes, event handlers, and added, moved or
// removed children. Nodes that stay keep their focus, cursor, scroll and
// CSS transitions, and the browser only lays out what changed.
//
// Islands: ForgeWebUI.island(name, render) returns one node that keeps
// itself up to date. A parent that shows it skips it when it re-renders, and
// the island re-renders only when the signals it read change.
//
// Lists: give each row a `key` prop (h("li", { key: item.id }, ...)) so rows
// are matched by key, not position. Removing or reordering rows then moves
// the existing nodes instead of rewriting every row after the change.
//
// h() records what morph needs on each element:
//   __forgeKey  the `key` prop
//   __forgeOn   event handlers by type (one shared listener per type)
//   __forgeRef  the `ref` callback, called again with the node that stays
//   __forgeSet  props set as DOM properties (value, checked, selected)
(function (global) {
    const ForgeWebUI = (global.ForgeWebUI = global.ForgeWebUI || {});

    const PROPERTY_PROPS = ["value", "checked", "selected"];

    // One listener per event type per element; it calls whatever handler
    // the latest render gave that element.
    function dispatchForgeEvent(event) {
        const handler = this.__forgeOn && this.__forgeOn[event.type];
        if (typeof handler === "function") {
            return handler.call(this, event);
        }
        return undefined;
    }

    function setHandler(node, type, handler) {
        node.__forgeOn = node.__forgeOn || {};
        node.__forgeListening = node.__forgeListening || {};
        node.__forgeOn[type] = handler;
        if (!node.__forgeListening[type]) {
            node.addEventListener(type, dispatchForgeEvent);
            node.__forgeListening[type] = true;
        }
    }

    function keyOf(node) {
        return node && node.__forgeKey !== undefined && node.__forgeKey !== null
            ? node.__forgeKey
            : null;
    }

    function sameKind(a, b) {
        return (
            a.nodeType === b.nodeType &&
            a.nodeName === b.nodeName &&
            a.namespaceURI === b.namespaceURI
        );
    }

    function syncAttributes(current, next) {
        const nextAttributes = next.attributes;
        for (let index = 0; index < nextAttributes.length; index += 1) {
            const attribute = nextAttributes[index];
            if (current.getAttribute(attribute.name) !== attribute.value) {
                current.setAttribute(attribute.name, attribute.value);
            }
        }

        const currentAttributes = current.attributes;
        for (let index = currentAttributes.length - 1; index >= 0; index -= 1) {
            const name = currentAttributes[index].name;
            if (!next.hasAttribute(name)) {
                current.removeAttribute(name);
            }
        }
    }

    function syncHandlers(current, next) {
        const nextHandlers = next.__forgeOn || {};
        const currentHandlers = current.__forgeOn || {};
        Object.keys(currentHandlers).forEach((type) => {
            if (!(type in nextHandlers)) {
                currentHandlers[type] = null;
            }
        });
        Object.keys(nextHandlers).forEach((type) => {
            setHandler(current, type, nextHandlers[type]);
        });
    }

    // Only props the render set on purpose are copied, so text a player is
    // typing into an input without a `value` prop is left alone.
    function syncProperties(current, next) {
        const set = next.__forgeSet;
        if (!set) {
            return;
        }
        PROPERTY_PROPS.forEach((prop) => {
            if (set[prop] && current[prop] !== next[prop]) {
                current[prop] = next[prop];
            }
        });
    }

    function morphNode(current, next) {
        if (current === next) {
            return;
        }

        if (current.nodeType === Node.TEXT_NODE) {
            if (current.nodeValue !== next.nodeValue) {
                current.nodeValue = next.nodeValue;
            }
            return;
        }

        if (current.nodeType !== Node.ELEMENT_NODE) {
            current.replaceWith(next);
            return;
        }

        syncAttributes(current, next);
        syncHandlers(current, next);
        current.__forgeKey = next.__forgeKey;
        current.__forgeSet = next.__forgeSet;
        morphChildren(current, Array.from(next.childNodes));
        // After the children, so a <select> has its options first.
        syncProperties(current, next);

        if (typeof next.__forgeRef === "function") {
            current.__forgeRef = next.__forgeRef;
            next.__forgeRef(current);
        }
    }

    // Make parent's children match nextChildren, reusing nodes where it can.
    function morphChildren(parent, nextChildren) {
        const keyed = new Map();
        for (let child = parent.firstChild; child; child = child.nextSibling) {
            const key = keyOf(child);
            if (key !== null) {
                keyed.set(key, child);
            }
        }

        let cursor = parent.firstChild;
        nextChildren.forEach((nextChild) => {
            const key = keyOf(nextChild);
            let match = null;

            // An island is the same node on every render (building the new
            // tree may even have moved it there), so it is only put back in
            // place, never morphed.
            if (nextChild.__forgeIsland) {
                if (nextChild !== cursor) {
                    parent.insertBefore(nextChild, cursor);
                } else {
                    cursor = cursor.nextSibling;
                }
                if (key !== null) {
                    keyed.delete(key);
                }
                return;
            }

            if (key !== null) {
                match = keyed.get(key) || null;
                if (match && sameKind(match, nextChild)) {
                    keyed.delete(key);
                } else {
                    match = null;
                }
            } else if (
                cursor &&
                keyOf(cursor) === null &&
                sameKind(cursor, nextChild)
            ) {
                match = cursor;
            }

            if (!match) {
                parent.insertBefore(nextChild, cursor);
                return;
            }

            if (match === cursor) {
                cursor = cursor.nextSibling;
            } else {
                parent.insertBefore(match, cursor);
            }
            morphNode(match, nextChild);
        });

        while (cursor) {
            const next = cursor.nextSibling;
            parent.removeChild(cursor);
            cursor = next;
        }
    }

    // Update container so it shows node (a node or a fragment).
    function patch(container, node) {
        const nextChildren =
            node.nodeType === Node.DOCUMENT_FRAGMENT_NODE
                ? Array.from(node.childNodes)
                : [node];
        morphChildren(container, nextChildren);
    }

    ForgeWebUI.morph = { patch, morphChildren, setHandler };
})(window);
