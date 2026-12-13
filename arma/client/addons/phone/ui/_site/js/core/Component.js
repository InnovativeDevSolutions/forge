/** @format */

/**
 * @fileoverview Core Component class that provides the foundation for all UI components
 * in the phone application. Implements a lightweight component lifecycle and virtual DOM-like
 * functionality without external dependencies.
 */

/**
 * Base Component class that handles rendering, lifecycle events, and state management.
 * Provides a React-like component interface for building UI elements.
 *
 * @class
 * @example
 * class MyComponent extends Component {
 *   constructor(props) {
 *     super(props);
 *     this.state = { count: 0 };
 *   }
 *
 *   render() {
 *     return this.createElement('div', {}, `Count: ${this.state.count}`);
 *   }
 * }
 */
class Component {
    /**
     * Creates a new Component instance.
     * @param {Object} props - Initial properties for the component
     */
    /** Mounted components, checked by sweep() for ones that left the page. */
    static live = new Set();
    static sweepPending = false;

    /**
     * Unmounts every component whose element was on the page and no longer
     * is. A redraw builds new child components and apps mount theirs into
     * fresh containers, so the replaced ones (and their timers and
     * subscriptions) would otherwise keep running. A component that has not
     * reached the page yet is left alone until it does.
     */
    static sweep() {
        Component.sweepPending = false;
        Component.live.forEach((component) => {
            if (!component.mounted || !component.element) {
                Component.live.delete(component);
            } else if (component.element.isConnected) {
                component.wasConnected = true;
            } else if (component.wasConnected) {
                component.unmount();
            }
        });
    }

    /** Runs sweep() once after the current redraws finish. */
    static scheduleSweep() {
        if (Component.sweepPending) return;
        Component.sweepPending = true;
        setTimeout(Component.sweep, 0);
    }

    /** Text-entry fields whose typed text a redraw keeps. */
    static TEXT_FIELDS = 'textarea, input:not([type]), input[type="text"], input[type="search"], ' +
        'input[type="email"], input[type="tel"], input[type="url"], input[type="number"], input[type="password"]';

    /** Identifies "the same field" in the old and new render. */
    static fieldKey(field) {
        return [
            field.tagName,
            field.type,
            field.name,
            field.id,
            field.getAttribute('aria-label'),
            field.getAttribute('placeholder'),
            field.className
        ].join('|');
    }

    /** Value, cursor and focus of each text field, by key and occurrence. */
    static readTextFields(root) {
        const states = new Map();
        root.querySelectorAll(Component.TEXT_FIELDS).forEach((field) => {
            const key = Component.fieldKey(field);
            if (!states.has(key)) states.set(key, []);
            let selectionStart = null;
            let selectionEnd = null;
            try {
                selectionStart = field.selectionStart;
                selectionEnd = field.selectionEnd;
            } catch (error) {
                // Some input types have no selection.
            }
            states.get(key).push({
                value: field.value,
                selectionStart,
                selectionEnd,
                isFocused: document.activeElement === field
            });
        });
        return states;
    }

    /**
     * Puts typed text back into the matching fields of a new render. The new
     * fields are kept (their listeners belong to the new components), and a
     * field whose text differs from what was rendered gets an input event,
     * so its component's state matches what the user sees (and a change
     * event, for components that only listen for that).
     */
    static restoreTextFields(root, states) {
        if (states.size === 0) return;
        const seen = new Map();
        root.querySelectorAll(Component.TEXT_FIELDS).forEach((field) => {
            const key = Component.fieldKey(field);
            const index = seen.get(key) || 0;
            seen.set(key, index + 1);
            const state = (states.get(key) || [])[index];
            if (!state) return;

            if (field.value !== state.value) {
                field.value = state.value;
                field.dispatchEvent(new Event('input', { bubbles: true }));
                field.dispatchEvent(new Event('change', { bubbles: true }));
            }
            if (state.isFocused) {
                field.focus();
                try {
                    if (state.selectionStart !== null) {
                        field.setSelectionRange(state.selectionStart, state.selectionEnd);
                    }
                } catch (error) {
                    // Some input types have no selection.
                }
            }
        });
    }

    constructor(props = {}) {
        this.props = props;
        this.state = {};
        this.element = null;
        this.children = [];
        this.eventListeners = new Map();
        this.mounted = false;
        this.wasConnected = false;
        this.pendingUpdate = false;
    }

    /**
     * Updates component state and triggers a re-render.
     * State updates are batched to prevent multiple renders in the same tick.
     *
     * @param {Object} newState - Object containing state updates
     */
    setState(newState) {
        const prevState = { ...this.state };
        this.state = { ...this.state, ...newState };

        // Prevent multiple updates in the same tick
        if (!this.pendingUpdate) {
            this.pendingUpdate = true;
            setTimeout(() => {
                this.pendingUpdate = false;
                this.updateComponent(prevState);
            }, 0);
        }
    }

    /**
     * Internal method to handle component updates.
     * Manages the re-rendering process and maintains child component state.
     *
     * @private
     * @param {Object} prevState - Previous state before update
     */
    updateComponent(prevState) {
        // Call onStateChange hook
        this.onStateChange(prevState, this.state);

        // Re-render and update DOM
        if (this.element && this.element.parentNode) {
            const container = this.element.parentNode;
            const oldElement = this.element;

            // What the user typed, so it survives the redraw.
            const fieldStates = Component.readTextFields(oldElement);

            // render() creates new child components; keep the old ones so
            // they can be unmounted once replaced.
            const oldChildren = this.children;
            this.children = [];

            // Create new element
            const newElement = this.render();

            // Update the DOM while preserving input elements
            if (oldElement && newElement) {
                // Replace the old element with the new one
                container.replaceChild(newElement, oldElement);
                this.element = newElement;

                Component.restoreTextFields(newElement, fieldStates);

                // Unmount the children this render replaced, stopping
                // their timers and subscriptions.
                oldChildren.forEach((child) => {
                    if (child.mounted && !this.children.includes(child)) {
                        child.unmount();
                    }
                });
            } else {
                this.children = oldChildren;
            }
            Component.scheduleSweep();
        }
    }

    /**
     * Lifecycle method called when state changes.
     * Override in subclasses to handle state updates.
     *
     * @param {Object} prevState - Previous state
     * @param {Object} newState - New state
     */
    onStateChange(prevState, newState) {
        // Override in subclasses if needed
    }

    /**
     * Mounts the component to a DOM container.
     * Handles initial render and lifecycle methods.
     *
     * @param {HTMLElement} container - DOM element to mount component into
     * @returns {Component} The component instance
     */
    mount(container) {
        // Skip if already mounted to this container
        if (this.mounted && this.element && this.element.parentNode === container) {
            return this;
        }

        const newElement = this.render();
        if (this.element && this.element.parentNode) {
            this.element.parentNode.replaceChild(newElement, this.element);
        } else {
            container.appendChild(newElement);
        }
        this.element = newElement;

        // Call componentDidMount after mounting
        if (!this.mounted && this.componentDidMount) {
            this.componentDidMount();
        }
        this.mounted = true;
        Component.live.add(this);
        Component.scheduleSweep();
        return this;
    }

    /**
     * Creates a DOM element with specified properties and children.
     * Handles event listeners, styles, and refs.
     *
     * @param {string} tag - HTML tag name
     * @param {Object} props - Element properties and attributes
     * @param {...(string|number|Component|HTMLElement)} children - Child elements
     * @returns {HTMLElement} Created DOM element
     */
    createElement(tag, props = {}, ...children) {
        const element = document.createElement(tag);

        // Set attributes and properties
        Object.entries(props).forEach(([key, value]) => {
            if (key.startsWith('on') && typeof value === 'function') {
                const event = key.slice(2).toLowerCase();
                element.addEventListener(event, value);

                // Store event listener for cleanup
                if (!this.eventListeners.has(element)) {
                    this.eventListeners.set(element, []);
                }
                this.eventListeners.get(element).push({ event, handler: value });
            } else if (key === 'className') {
                element.className = value;
            } else if (key === 'style' && typeof value === 'object') {
                Object.assign(element.style, value);
            } else if (key === 'ref' && typeof value === 'function') {
                value(element);
            } else if (typeof value === 'boolean') {
                if (value) {
                    element.setAttribute(key, key);
                }
            } else if (value !== null && value !== undefined) {
                element.setAttribute(key, value);
            } else {
                return;
            }
        });

        // Add children
        children.flat().forEach((child) => {
            if (child === null || child === undefined) {
                return;
            }

            if (typeof child === 'string' || typeof child === 'number') {
                element.appendChild(document.createTextNode(child));
            } else if (child instanceof Component) {
                child.mount(element);
                this.children.push(child);
            } else if (child instanceof HTMLElement) {
                element.appendChild(child);
            }
        });

        return element;
    }

    /**
     * Renders the component's DOM representation.
     * Must be overridden by subclasses to define component structure.
     *
     * @returns {HTMLElement} The rendered DOM element
     */
    render() {
        // Override in subclasses
        return this.createElement('div');
    }

    /**
     * Unmounts the component and cleans up resources.
     * Removes event listeners and unmounts children.
     */
    unmount() {
        // Call componentWillUnmount before cleanup
        if (this.mounted && this.componentWillUnmount) {
            this.componentWillUnmount();
        }

        // Clean up event listeners
        this.eventListeners.forEach((listeners, element) => {
            listeners.forEach(({ event, handler }) => {
                element.removeEventListener(event, handler);
            });
        });
        this.eventListeners.clear();

        // Unmount children
        this.children.forEach((child) => {
            if (child.mounted) {
                child.unmount();
            }
        });
        this.children = [];

        // Remove from DOM
        if (this.element && this.element.parentNode) {
            this.element.parentNode.removeChild(this.element);
        }
        this.element = null;
        this.mounted = false;
        Component.live.delete(this);
    }
}
