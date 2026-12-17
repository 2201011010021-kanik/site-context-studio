import test from 'node:test';
import assert from 'node:assert/strict';
import {saveDownload} from './public/native-export.js';

test('iPhone export bridge sends a large image in ordered, complete chunks',async()=>{
  const messages=[];
  globalThis.webkit={messageHandlers:{studioExport:{postMessage:message=>messages.push(message)}}};
  try{
    const bytes=Uint8Array.from({length:140000},(_,index)=>index%251);
    await saveDownload(new Blob([bytes],{type:'image/png'}),'site-illustration.png');
    assert.equal(messages[0].type,'begin');
    assert.equal(messages[0].name,'site-illustration.png');
    assert.equal(messages[0].size,bytes.length);
    assert.equal(messages.at(-1).type,'end');
    assert.ok(messages.filter(message=>message.type==='chunk').length>1);
    assert.ok(messages.every(message=>message.id===messages[0].id));
    const rebuilt=Buffer.concat(messages.filter(message=>message.type==='chunk').map(message=>Buffer.from(message.data,'base64')));
    assert.deepEqual(rebuilt,Buffer.from(bytes));
  }finally{delete globalThis.webkit;}
});
