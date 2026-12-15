const test = require('node:test');
const assert = require('node:assert/strict');
let mic;
global.window = {webkitSpeechRecognition: class {
  start() { mic = this; }
  stop() { this.stopped = true; }
  abort() { this.aborted = true; }
  result(transcript, isFinal) {
    this.onresult({results:[{0:{transcript}, isFinal}]});
  }
}};
require('../web/voice_entry.js');
const voice = window.doctorVoice;
test('stop waits for final speech instead of cancelling', async () => {
  const result = voice.listen();
  mic.result('ăn',false);
  voice.stop();
  assert.ok(mic.stopped && !mic.aborted);
  mic.result('ăn sáng 35 nghìn',true);
  mic.onend();
  assert.equal(await result,'ăn sáng 35 nghìn');
});
test('mobile end with interim only', async () => {
  const result = voice.listen();
  mic.result('cà phê 20k',false);
  mic.onend();
  assert.equal(await result,'cà phê 20k');
});
test('cancel and late callbacks do not affect new session', async () => {
  const result = voice.listen();
  const old = mic;
  voice.cancel();
  await assert.rejects(result,/aborted/);
  assert.ok(old.aborted);
  const next = voice.listen();
  old.onend();
  mic.onerror({error:'not-allowed'});
  await assert.rejects(next,/not-allowed/);
});
