'use client';
import Link from 'next/link';
import {usePathname} from 'next/navigation';
export default function CommunityNavigation(){
 const path=usePathname(),mine=['/posts','/followers','/following'].includes(path);
 if(path==='/feed')return <details className="community-switcher"><summary aria-label="Feed menu">Feed</summary><nav aria-label="Feed sections"><Link href="/online-feed">Feed</Link><Link href="/posts">My posts</Link><Link href="/feed" aria-current="page">Diary & memories</Link></nav></details>;
 return <><nav className="community-tabs" aria-label="Feed sections"><Link href="/online-feed" aria-current={path==='/online-feed'?'page':undefined}>Feed</Link><Link href="/posts" aria-current={mine?'page':undefined}>My posts</Link><Link href="/feed" aria-current={path==='/feed'?'page':undefined}>Diary & memories</Link></nav>{mine&&<nav className="community-tabs community-subtabs" aria-label="My posts sections"><Link href="/posts" aria-current={path==='/posts'?'page':undefined}>Posts</Link><Link href="/followers" aria-current={path==='/followers'?'page':undefined}>Followers</Link><Link href="/following" aria-current={path==='/following'?'page':undefined}>Following</Link></nav>}</>;
}
