import {test,expect,type Page} from '@playwright/test';
async function mount(page:Page){
 const rows=[[2,'Father','Dad','MALE'],[3,'Mother','Mum','FEMALE'],[4,'Brother','Brother','MALE'],[5,'Wife','Partner','FEMALE']].map(([id,type,name,gender])=>({id,type,person:{id,displayName:name,gender,accountStatus:'MANAGED'},visibilityScope:'RELATIVES'}));
 let writes=0;
 await page.addInitScript(()=>localStorage.setItem('myaaptha.web-session.metadata',JSON.stringify({expiresIn:3600,receivedAtEpochMs:Date.now(),expiresAtEpochMs:Date.now()+3600000})));
 await page.route('**/api/**',async route=>{const path=new URL(route.request().url()).pathname;if(route.request().method()!=='GET'&&path!=='/api/network/presence/heartbeat')writes++;let data:unknown=[];
 if(path==='/api/auth/me')data={id:1,username:'Owner',role:'USER'};
 else if(path==='/api/profile/me')data={firstName:'Owner',gender:'MALE',photos:[]};
 else if(path==='/api/settings/me')data={};else if(path.includes('unread'))data={count:0};else if(path==='/api/network/relationships')data=rows;
 await route.fulfill({json:data});});
 await page.goto('/relationship-tree');return ()=>writes;
}
test('selecting any person changes kinship labels and both parents have a heart',async({page},info)=>{
 const writes=await mount(page),graph=page.locator('.family-diagram'),wife=graph.locator('[data-family-person="5"]'),dad=graph.locator('[data-family-person="2"]'),mum=graph.locator('[data-family-person="3"]');
 await expect(dad.locator('.compact-relationship-label')).toHaveText('Father');await expect(graph.locator('[data-parent-pair="2:3"] .family-pair-heart')).toHaveText('Co-parents; marriage not recorded♥');
 await wife.locator('article').focus();await wife.locator('article').press('Enter');
 await expect(wife).toHaveAttribute('data-family-reference','true');await expect(dad.locator('.compact-relationship-label')).toHaveText('Father-in-law');await expect(mum.locator('.compact-relationship-label')).toHaveText('Mother-in-law');
 await expect(graph.locator('[data-family-self] small')).toHaveText('Husband');
 await wife.getByRole('button',{name:'Quick edit',exact:true}).click();await expect(page.getByRole('dialog',{name:'Edit relationship',exact:true}).getByRole('combobox',{name:'Relationship',exact:true})).toHaveValue('Wife');await page.getByRole('dialog',{name:'Edit relationship',exact:true}).getByRole('button',{name:'Cancel',exact:true}).click();
 await graph.getByRole('button',{name:'My view',exact:true}).click();await expect(dad.locator('.compact-relationship-label')).toHaveText('Father');
 await wife.locator('.person-avatar-link').click();await expect(page).toHaveURL(/relationship-tree/);await expect(dad.locator('.compact-relationship-label')).toHaveText('Father-in-law');
 expect(writes()).toBe(0);
 for(const mode of ['Heritage','Compact','Modern']){await page.getByRole('group',{name:'Family tree view',exact:true}).getByRole('button',{name:new RegExp(mode)}).click();await expect(dad.locator('.compact-relationship-label')).toHaveText('Father-in-law');}
 await page.screenshot({path:info.outputPath('selected-person-perspective.png'),fullPage:true});
});
