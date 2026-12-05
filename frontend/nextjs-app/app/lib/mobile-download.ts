import release from '../../public/mobile-app-release.json';
export const androidRelease=release;
export const androidApkSize=`${(release.bytes/1000000).toFixed(1)} MB`;
