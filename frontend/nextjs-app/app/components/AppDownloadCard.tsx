import Image from 'next/image';
import {androidApkSize,androidRelease} from '../lib/mobile-download';
import './app-download.css';

export default function AppDownloadCard(){
 return <section className="app-download-card" aria-label="Android app download"><div className="app-download-badge" aria-hidden="true">↓</div><div className="app-download-copy"><span className="app-download-eyebrow">ANDROID BETA</span><h2>Take MyAaptha with you</h2><p>Scan the QR code or download the app on your phone.</p><small>v{androidRelease.version} · Android {androidRelease.minimumAndroid}+ · {androidApkSize}</small><div className="app-download-actions"><a className="app-download-primary" href={androidRelease.apkUrl}>Download Android APK</a><a href="/download">Download page & share link</a></div></div><a className="app-download-qr" href="/download" aria-label="Open the Android app download page"><Image src={androidRelease.qrImage} width={104} height={104} unoptimized alt="QR code for the MyAaptha Android download page"/><span>Scan to download</span></a></section>;
}
