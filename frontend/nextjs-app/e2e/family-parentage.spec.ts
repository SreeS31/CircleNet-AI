import {test,expect,type Page} from '@playwright/test';
const person=(id:number,name:string,gender='MALE')=>({id,displayName:name,gender,identityType:'MANAGED',accountStatus:'MANAGED'});
const row=(id:number,type:string,name:string,anchor?:number,co?:number)=>({id,type,person:person(id,name,['Mother','Wife','Sister','Daughter'].includes(type)?'FEMALE':'MALE'),visibilityScope:'RELATIVES',relativeToUserId:anchor,coParentUserId:co});
async function mount(page:Page,multiple=false){
 const rows=[row(2,'Father','Father'),row(3,'Mother','Mother'),row(4,'Brother','Brother one'),row(5,'Brother','Brother two'),row(6,'Sister','Sister'),row(7,'Wife','My wife'),row(8,'Wife','First brother wife',4),row(9,'Wife','Second brother wife',5),row(10,'Husband','Sister husband',6),row(11,'Father','Grandfather',2),row(12,'Wife','Grandmother one',11),row(13,'Wife','Grandmother two',11),row(14,'Son','Uncle one',11,12),row(15,'Son','Uncle two',11,13)];
 if(multiple)rows.push(row(16,'Wife','Other wife'));
 let submitted:Record<string,unknown>|undefined;
 await page.addInitScript(()=>localStorage.setItem('myaaptha.web-session.metadata',JSON.stringify({expiresIn:3600,receivedAtEpochMs:Date.now(),expiresAtEpochMs:Date.now()+3600000})));
 await page.route('**/api/**',async route=>{const path=new URL(route.request().url()).pathname;let data:unknown=[];
  if(path==='/api/auth/me')data={id:1,username:'Owner',role:'USER'};
  else if(path==='/api/profile/me')data={firstName:'Owner',gender:'MALE',photos:[]};
  else if(path==='/api/settings/me')data={};
  else if(path.includes('unread'))data={count:0};
  else if(path==='/api/network/relationships')data=rows;
  else if(path==='/api/network/relationships/parent-options')data=multiple?[person(7,'My wife','FEMALE'),person(16,'Other wife','FEMALE')]:[person(7,'My wife','FEMALE')];
  else if(path==='/api/network/relationships/add-person'){submitted=route.request().postDataJSON();data=row(20,'Son','Child',undefined,Number(submitted!.coParentUserId));}
  await route.fulfill({json:data});
 });
 await page.goto('/relationship-tree');return {submitted:()=>submitted};
}
test('shared parents connect all four sibling households; spouses have separate child branches',async({page},info)=>{
 await mount(page);const graph=page.locator('.family-diagram');await expect(graph.locator('[data-parent-group="2:3"]')).toHaveAttribute('data-children',/-1/);
 const children=(await graph.locator('[data-parent-group="2:3"]').getAttribute('data-children'))!.split(',').sort();expect(children).toEqual(['-1','4','5','6'].sort());
 await page.getByRole('button',{name:'Expand all',exact:true}).click();
 await expect(graph.locator('[data-parent-group="11:12"]')).toHaveAttribute('data-children','14');await expect(graph.locator('[data-parent-group="11:13"]')).toHaveAttribute('data-children','15');
 await expect(graph.locator('[data-parent-group="11"]')).toContainText('Other parent not specified');
 const boxes=await graph.locator('[data-family-person]').evaluateAll(nodes=>nodes.map(n=>({id:n.getAttribute('data-family-person'),left:(n as HTMLElement).offsetLeft,top:(n as HTMLElement).offsetTop,width:(n as HTMLElement).offsetWidth,height:(n as HTMLElement).offsetHeight})));
 expect(new Set(boxes.map(n=>n.id)).size).toBe(15);
 for(let i=0;i<boxes.length;i++)for(let j=i+1;j<boxes.length;j++){const a=boxes[i],b=boxes[j];expect(a.left+a.width<=b.left||b.left+b.width<=a.left||a.top+a.height<=b.top||b.top+b.height<=a.top).toBe(true);}
 await graph.getByRole('button',{name:'Fit family',exact:true}).click();await graph.scrollIntoViewIfNeeded();await page.screenshot({path:info.outputPath('family-households.png'),fullPage:true});
});
for(const multiple of [false,true])test(`other-parent selector appears only for multiple partners (${multiple})`,async({page})=>{
 const {submitted}=await mount(page,multiple),panel=page.locator('#add-network-person');await panel.locator(':scope > summary').click();
 await panel.getByRole('radio',{name:'Managed person',exact:true}).check();await panel.getByPlaceholder('Full name',{exact:true}).fill('Child');
 const relation=panel.locator('.quick-add-relationship');await relation.locator('summary').click();await relation.getByRole('searchbox').fill('Son');await relation.getByRole('searchbox').press('Enter');
 const view=panel.locator('.quick-add-visibility');await view.locator('summary').click();await view.getByRole('searchbox').fill('Relatives');await view.getByRole('searchbox').press('Enter');
 const choice=panel.getByRole('combobox',{name:'Other parent',exact:true}),save=panel.getByRole('button',{name:'Add person',exact:true});
 if(multiple){await expect(choice).toBeVisible();await expect(save).toBeDisabled();await choice.selectOption('16');}else await expect(choice).toHaveCount(0);
 await expect(save).toBeEnabled();await save.click();await expect.poll(()=>submitted()?.fullName).toBe('Child');if(multiple)expect(submitted()?.coParentUserId).toBe(16);
});
