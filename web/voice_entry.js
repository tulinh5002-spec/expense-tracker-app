// Trigger recognition only from a user gesture.
(() => {
  let active;
  window.doctorVoice = {
    supported: () => !!(window.SpeechRecognition || window.webkitSpeechRecognition),
    stop: () => active?.stop(),
    cancel: () => active?.cancel(),
    listen: () => new Promise((resolve, reject) => {
      active?.cancel();
      const Recognition = window.SpeechRecognition || window.webkitSpeechRecognition;
      const speech = new Recognition();
      speech.lang = 'vi-VN';
      speech.continuous = false;
      speech.interimResults = true;
      let pending = '', timer, stopping = false;
      function finish(error) {
        if (active !== session) return;
        clearTimeout(timer);
        active = null;
        if (error || !pending) reject(Error(error || 'no-speech'));
        else resolve(pending);
      }
      const session = active = {
        cancel() {
          finish('aborted');
          try { speech.abort(); } catch (_) {}
        },
        stop() {
          if (stopping) return;
          stopping = true;
          clearTimeout(timer);
          timer = setTimeout(() => {
            finish();
            try { speech.abort(); } catch (_) {}
          }, 3000);
          try { speech.stop(); } catch (_) { finish(); }
        }
      };
      speech.onresult = event => {
        const parts = Array.from(event.results);
        pending = parts.map(r => r[0].transcript.trim()).join(' ').trim();
        if (pending && parts.every(r => r.isFinal)) finish();
      };
      speech.onerror = event => finish(event.error);
      speech.onend = () => finish();
      timer = setTimeout(session.stop, 18000);
      try { speech.start(); } catch (error) { finish(error.name); }
    })
  };
})();
