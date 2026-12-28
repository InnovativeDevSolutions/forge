/**
 * @format
 * @class RecentCalls
 * @extends Component
 * @description Lists the player's last calls, newest first. Clicking one calls
 * that number back. The game keeps the list in the player's profile.
 */
class RecentCalls extends Component {
    static labels = {
        outgoing: 'Outgoing',
        incoming: 'Incoming',
        missed: 'Missed',
        declined: 'Declined'
    };

    // Time for today's calls, otherwise the date.
    static whenText(at) {
        const date = new Date(at);
        if (Number.isNaN(date.getTime())) return '';
        return date.toDateString() === new Date().toDateString()
            ? date.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })
            : date.toLocaleDateString([], { month: 'short', day: 'numeric' });
    }

    renderCall(call) {
        const name = findCallName(call) || formatDialedNumber(call.phone) || 'Unknown number';
        const label = RecentCalls.labels[call.type] || 'Call';
        const detail = call.duration > 0 ? `${label}, ${formatCallTime(call.duration)}` : label;

        return this.createElement(
            'button',
            {
                className: `recent-call ${call.type}`,
                onClick: () => dialNumber(call.phone),
                disabled: !call.phone,
                'aria-label': `Call ${name}. ${detail}`
            },
            this.createElement(
                'span',
                { className: 'recent-call-main' },
                this.createElement('span', { className: 'recent-call-name' }, name),
                this.createElement('span', { className: 'recent-call-detail' }, detail)
            ),
            this.createElement('span', { className: 'recent-call-when' }, RecentCalls.whenText(call.at))
        );
    }

    render() {
        const calls = globalState.getState().recentCalls;

        return this.createElement(
            'div',
            { className: 'recent-calls' },
            this.createElement(
                'div',
                { className: 'recent-calls-header' },
                this.createElement('h2', {}, 'Recents'),
                calls.length > 0 && this.createElement(
                    'button',
                    { className: 'recent-calls-clear', onClick: () => clearRecentCalls() },
                    'Clear'
                )
            ),
            calls.length === 0
                ? this.createElement('p', { className: 'recent-calls-empty' }, 'No recent calls')
                : this.createElement('div', { className: 'recent-calls-list' }, ...calls.map((call) => this.renderCall(call)))
        );
    }
}
