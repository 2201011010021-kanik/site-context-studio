const chunkSize=48*1024;

export async function saveDownload(blob,filename){
  const native=globalThis.webkit?.messageHandlers?.studioExport;
  if(!native){
    const url=URL.createObjectURL(blob),link=document.createElement('a');
    link.href=url;link.download=filename;document.body.append(link);link.click();link.remove();
    setTimeout(()=>URL.revokeObjectURL(url),30000);
    return;
  }
  const id=globalThis.crypto?.randomUUID?.()||`${Date.now()}-${Math.random()}`;
  native.postMessage({type:'begin',id,name:filename,size:blob.size});
  try{
    for(let offset=0;offset<blob.size;offset+=chunkSize){
      const bytes=new Uint8Array(await blob.slice(offset,offset+chunkSize).arrayBuffer());
      let binary='';for(const byte of bytes)binary+=String.fromCharCode(byte);
      native.postMessage({type:'chunk',id,data:btoa(binary)});
    }
    native.postMessage({type:'end',id});
  }catch(error){native.postMessage({type:'abort',id});throw error;}
}
