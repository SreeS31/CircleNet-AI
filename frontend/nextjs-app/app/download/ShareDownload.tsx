'use client';
import {useState} from 'react';
import {androidRelease} from '../lib/mobile-download';
export default function ShareDownload(){
 const [status,setStatus]=useState('');
 async function copy(){try{await navigator.clipboard.writeText(androidRelease.downloadPageUrl);setStatus('Download link copied.');}catch{setStatus('Select the link below and copy it to share.');}}
 async function share(){if(!navigator.share){await copy();return;}try{await navigator.share({title:'MyAaptha for Android',text:'Download the MyAaptha Android beta app.',url:androidRelease.downloadPageUrl});setStatus('');}catch(e){if((e as DOMException).name!=='AbortError')setStatus('Select and copy the download link below.');}}
 return <div className="download-share"><div><button type="button" onClick={()=>void copy()}>Copy download link</button><button type="button" onClick={()=>void share()}>Share link</button><a href={androidRelease.qrImage} download="MyAaptha-Android-download-QR.png">Save QR code</a></div><label>Share this page<input readOnly value={androidRelease.downloadPageUrl} onFocus={event=>event.currentTarget.select()}/></label><p role="status" aria-live="polite">{status}</p></div>;
}
