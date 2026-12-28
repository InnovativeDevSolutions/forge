/**
 * @format
 * @class CallScreen
 * @extends Component
 * @description Shows the current call: calling, incoming, connected or just
 * ended. The game owns the call; the buttons ask it to act, and it sends the
 * new state back through updateCall and endCall (see global.js).
 */
class CallScreen extends Component {
    constructor(props = {}) {
        super(props);
        this.timer = null;
        this.statusElement = null;
        this.tick = this.tick.bind(this);
    }

    componentDidMount() {
        if (this.props.call.state === 'active') {
            this.timer = setInterval(this.tick, 500);
        }
    }

    componentWillUnmount() {
        clearInterval(this.timer);
    }

    // Changes only the text, so the buttons aren't redrawn every second.
    tick() {
        if (this.statusElement) {
            this.statusElement.textContent = CallScreen.statusText(this.props.call);
        }
    }

    static statusText(call) {
        switch (call.state) {
            case 'incoming':
                return 'Incoming call';
            case 'active':
                return formatCallTime((Date.now() - call.startedAt) / 1000) + (call.muted ? ' - Muted' : '');
            case 'ended':
                return call.reason || 'Call ended';
            default:
                return 'Calling...';
        }
    }

    renderButton({ label, className, onClick, icon, text }) {
        const button = this.createElement(
            'button',
            { className: `call-button ${className}`, onClick, 'aria-label': label },
            text || ''
        );
        if (icon) {
            const image = this.createElement('img', { alt: '', style: { display: 'none' } });
            button.appendChild(image);
            PhoneMedia.loadImage(PhoneMedia.imagePath('images', 'light', icon)).then((content) => {
                image.src = content;
                image.style.display = 'block';
            }).catch((error) => console.error(`Failed to load ${icon}:`, error));
        }
        return this.createElement(
            'div',
            { className: 'call-button-group' },
            button,
            this.createElement('span', { 'aria-hidden': 'true' }, label)
        );
    }

    renderButtons(call) {
        const hangUp = (label) =>
            this.renderButton({ label, className: 'end', icon: 'HangUp.png', onClick: () => sendCallAction('hangup') });

        switch (call.state) {
            case 'incoming':
                return [
                    hangUp('Decline'),
                    this.renderButton({
                        label: 'Answer',
                        className: 'answer',
                        icon: 'Call.png',
                        onClick: () => sendCallAction('answer')
                    })
                ];
            case 'active':
                return [
                    this.renderButton({
                        label: call.muted ? 'Unmute' : 'Mute',
                        className: call.muted ? 'mute on' : 'mute',
                        text: CallScreen.micIcon(call.muted),
                        onClick: () => sendCallAction('mute')
                    }),
                    hangUp('Hang up')
                ];
            case 'ended':
                return [];
            default:
                return [hangUp('Cancel')];
        }
    }

    static micIcon(muted) {
        const holder = document.createElement('span');
        holder.className = 'call-mic';
        holder.innerHTML =
            '<svg width="28" height="28" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">' +
            '<rect x="9" y="2" width="6" height="12" rx="3"/><path d="M5 11a7 7 0 0 0 14 0M12 18v4"/>' +
            (muted ? '<path d="M3 3l18 18"/>' : '') +
            '</svg>';
        return holder;
    }

    render() {
        const { call } = this.props;
        const number = formatDialedNumber(call.phone);
        const name = findCallName(call) || number || 'Unknown number';

        this.statusElement = this.createElement('div', { className: 'call-status' }, CallScreen.statusText(call));

        return this.createElement(
            'div',
            { className: `call-screen ${call.state}`, role: 'region', 'aria-label': 'Phone call' },
            this.createElement(
                'div',
                { className: 'call-info' },
                this.createElement('div', { className: 'call-avatar', 'aria-hidden': 'true' }, findCallName(call) ? getInitials(name) : '#'),
                this.createElement('div', { className: 'call-name' }, name),
                name !== number && this.createElement('div', { className: 'call-number' }, number),
                this.statusElement
            ),
            this.createElement('div', { className: 'call-actions' }, ...this.renderButtons(call))
        );
    }
}
