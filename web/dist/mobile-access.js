import qrcode from './vendor/qr/qrcode.mjs';

// Project Pages uses /repository/; keep that directory and never share view state.
export function phoneAccessInfo(href) {
  const url = new URL('./', href);
  url.username = '';
  url.password = '';
  const host = url.hostname.toLowerCase();
  const loopback = host === 'localhost' || host.endsWith('.localhost') ||
    /^127\./.test(host) || ['0.0.0.0', '[::]', '[::1]'].includes(host);
  const supported = ['https:', 'http:'].includes(url.protocol);
  const localNetwork = /^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)/.test(host) ||
    host.endsWith('.local') || /^\[(f[cd]|fe[89ab])/.test(host);
  return { url: url.href, available: supported && !loopback, localNetwork, secure: url.protocol === 'https:' };
}

export function phoneQrSvg(url) {
  const code = qrcode(0, 'M');
  code.addData(url, 'Byte');
  code.make();
  return code.createSvgTag({ cellSize: 6, margin: 24, scalable: true,
    title: { text: 'Scan to open Thought Mosaic on your phone', id: 'mobile-access-qr-title' } });
}

function installPhoneAccess() {
  if (document.getElementById('mobile-access-dialog')) return;
  const trigger = document.createElement('button');
  trigger.type = 'button';
  trigger.className = 'mobile-access-trigger';
  trigger.dataset.openOnPhone = '';
  trigger.setAttribute('aria-haspopup', 'dialog');
  trigger.setAttribute('aria-controls', 'mobile-access-dialog');
  trigger.textContent = 'Open on phone';

  const modal = document.createElement('dialog');
  modal.id = 'mobile-access-dialog';
  modal.className = 'mobile-access-dialog';
  modal.setAttribute('aria-labelledby', 'mobile-access-title');
  modal.innerHTML = `<header class="mobile-access-header"><h2 id="mobile-access-title">Open on phone</h2><button type="button" class="mobile-access-close" aria-label="Close phone access">×</button></header>
    <div class="mobile-access-content">
      <p id="mobile-access-instructions">Scan with your phone camera, then open the link in Safari or Chrome.</p>
      <div id="mobile-access-qr" class="mobile-access-qr"></div>
      <p id="mobile-access-network" class="mobile-access-network" hidden></p>
      <div id="mobile-access-link-controls"><label for="mobile-access-url">Website link</label><input id="mobile-access-url" type="url" readonly spellcheck="false"><button type="button" id="mobile-access-copy" class="mobile-access-copy">Copy link</button></div>
      <p id="mobile-access-status" class="mobile-access-status" role="status" aria-live="polite"></p>
      <p class="mobile-access-note">Records stay in each browser. Opening on your phone does not sync records from this device.</p>
      <p class="mobile-access-note">For an app-style shortcut, use your phone browser’s Add to Home Screen option.</p>
    </div>`;
  document.body.append(trigger, modal);
  const find = id => modal.querySelector(`#${id}`);
  const status = find('mobile-access-status');
  const input = find('mobile-access-url');
  let returnFocus = null;

  function open() {
    if (modal.open) return;
    const info = phoneAccessInfo(window.location.href);
    returnFocus = document.activeElement;
    status.textContent = '';
    input.value = info.url;
    find('mobile-access-link-controls').hidden = !info.available;
    find('mobile-access-qr').replaceChildren();
    const network = find('mobile-access-network');
    network.hidden = info.available && info.secure && !info.localNetwork;
    if (!info.available) {
      network.textContent = 'This address only opens on this computer. Publish the website with HTTPS, then open its public link to get a phone QR code.';
    } else if (info.localNetwork) {
      network.textContent = 'Connect your phone to the same Wi-Fi as this computer. Keep the local server running.' +
        (info.secure ? '' : ' Camera and microphone access require HTTPS.');
    } else if (!info.secure) {
      network.textContent = 'This link uses HTTP. Use an HTTPS deployment for camera and microphone access.';
    }
    find('mobile-access-instructions').hidden = !info.available;
    if (info.available) {
      try { find('mobile-access-qr').innerHTML = phoneQrSvg(info.url); }
      catch { status.textContent = 'The QR code could not be created. Copy the website link instead.'; }
    }
    modal.showModal();
  }

  document.addEventListener('click', event => {
    if (event.target.closest('[data-open-on-phone]')) open();
  });
  modal.querySelector('.mobile-access-close').addEventListener('click', () => modal.close());
  modal.addEventListener('click', event => {
    if (event.target !== modal) return;
    const box = modal.getBoundingClientRect();
    if (event.clientX < box.left || event.clientX > box.right || event.clientY < box.top || event.clientY > box.bottom) modal.close();
  });
  // Keep application keyboard shortcuts from acting on the editor behind this modal.
  modal.addEventListener('keydown', event => event.stopPropagation());
  modal.addEventListener('paste', event => event.stopPropagation());
  modal.addEventListener('close', () => {
    if (returnFocus?.isConnected) returnFocus.focus({ preventScroll: true });
  });
  find('mobile-access-copy').addEventListener('click', async () => {
    try {
      if (!navigator.clipboard?.writeText) throw new Error('Clipboard unavailable');
      await navigator.clipboard.writeText(input.value);
      status.textContent = 'Link copied. Send it to your phone or a friend.';
    } catch {
      input.focus();
      input.select();
      status.textContent = 'Select and copy the website link above.';
    }
  });
  if (new URLSearchParams(window.location.search).get('share') === '1') open();
}

if (typeof document !== 'undefined') installPhoneAccess();
