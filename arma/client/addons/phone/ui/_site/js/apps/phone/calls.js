/**
 * @format
 * @fileoverview Phone calls: requests to the game, the state it sends back,
 * and the helpers the call screens share.
 *
 * globalState.call is null, or the current call: id, state (dialing, outgoing,
 * incoming, active or ended), uid, phone, name, muted, startedAt and reason.
 */

const CALL_ENDED_MS = 2000;

function sendPhoneEvent(event, data = {}) {
    if (typeof A3API === 'undefined') {
        console.warn(`A3API not available, cannot send ${event}`);
        return;
    }
    A3API.SendAlert(JSON.stringify({ event, data }));
}

/** action: answer, hangup or mute. */
function sendCallAction(action) {
    sendPhoneEvent(`phone::call::${action}`);
}

function dialNumber(phone) {
    const digits = String(phone || '').replace(/\D/g, '');
    const { call } = globalState.getState();
    if (!digits || (call && call.state !== 'ended')) return;
    sendPhoneEvent('phone::call::dial', { phone: digits });
}

function clearRecentCalls() {
    sendPhoneEvent('phone::clear::calls');
}

/** The game sends this whenever the call changes (SQF -> JS). */
function updateCall(data) {
    if (!data || typeof data !== 'object') return;

    const previous = globalState.getState().call;
    const isNew = !previous || previous.state === 'ended' || (data.state === 'incoming' && previous.id !== data.id);
    const updates = {
        call: { ...data, startedAt: Date.now() - (Number(data.elapsed) || 0) * 1000 }
    };
    // A new call comes to the front, over any open dialog. After that the
    // player can use other apps and return through the bar at the top.
    if (isNew) {
        Object.assign(updates, { currentApp: 'phone', showModal: false, showDeleteModal: false, selectedContact: null });
    }
    globalState.setState(updates);
}

/** The call is over; shows why for a moment (SQF -> JS). */
function endCall(reason) {
    const { call } = globalState.getState();
    if (!call) return;

    const ended = { ...call, state: 'ended', reason };
    globalState.setState({ call: ended });
    setTimeout(() => {
        // Unless another call has started since.
        if (globalState.getState().call === ended) {
            globalState.setState({ call: null });
        }
    }, CALL_ENDED_MS);
}

function loadRecentCalls(calls) {
    globalState.setState({ recentCalls: Array.isArray(calls) ? calls : [] });
}

/** A contact's name for a call, or '' when the number isn't a contact. */
function findCallName({ uid, phone }) {
    const contact = globalState.getState().contacts.find(
        (entry) => (uid && entry.uid === uid) || (phone && entry.phone === phone)
    );
    return contact ? contact.fullName || contact.name : '';
}

/** "0160123456" as "(016) 012-3456"; shorter numbers as far as they go. */
function formatDialedNumber(number) {
    const digits = String(number || '').replace(/\D/g, '');
    if (digits.length <= 3) return digits;
    if (digits.length <= 6) return `(${digits.slice(0, 3)}) ${digits.slice(3)}`;
    return `(${digits.slice(0, 3)}) ${digits.slice(3, 6)}-${digits.slice(6, 10)}`;
}

/** Seconds as MM:SS. */
function formatCallTime(seconds) {
    const total = Math.max(0, Math.floor(seconds));
    const pad = (value) => String(value).padStart(2, '0');
    return `${pad(Math.floor(total / 60))}:${pad(total % 60)}`;
}

/**
 * Tells the game when a text field is in use. During a call the game keeps
 * the keyboard, so push to talk works, except while the player types.
 */
let isTyping = false;
function reportTyping() {
    // Later, so a field that a redraw replaces has its focus back.
    setTimeout(() => {
        const field = document.activeElement;
        const active = Boolean(field && field.matches(Component.TEXT_FIELDS));
        if (active !== isTyping) {
            isTyping = active;
            sendPhoneEvent('phone::typing', { active });
        }
    }, 0);
}
document.addEventListener('focusin', reportTyping);
document.addEventListener('focusout', reportTyping);
// A field that is removed while in use sends no focusout.
setInterval(reportTyping, 500);

window.updateCall = updateCall;
window.endCall = endCall;
window.loadRecentCalls = loadRecentCalls;
