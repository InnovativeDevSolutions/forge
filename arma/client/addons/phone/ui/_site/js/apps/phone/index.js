/**
 * @fileoverview Main entry point for the Phone application
 *
 * Shows the current call if there is one, otherwise the keypad or the list of
 * recent calls. Exposed globally for use by the main app.
 */

class PhoneApp extends Component {
    renderTab(tab, label) {
        const isSelected = globalState.getState().phoneTab === tab;
        return this.createElement(
            'button',
            {
                className: isSelected ? 'phone-tab active' : 'phone-tab',
                role: 'tab',
                'aria-selected': String(isSelected),
                onClick: () => globalState.setState({ phoneTab: tab })
            },
            label
        );
    }

    render() {
        const { call, phoneTab } = globalState.getState();
        if (call) {
            return this.createElement('div', { className: 'phone-app' }, new CallScreen({ call }));
        }

        return this.createElement(
            'div',
            { className: 'phone-app' },
            phoneTab === 'recents' ? new RecentCalls() : new Dialpad(),
            this.createElement(
                'div',
                { className: 'phone-tabs', role: 'tablist' },
                this.renderTab('recents', 'Recents'),
                this.renderTab('keypad', 'Keypad')
            )
        );
    }
}

function initializePhoneApp(container) {
    new PhoneApp().mount(container);
}

// Make initialization function globally available
window.initializePhoneApp = initializePhoneApp;
