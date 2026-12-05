import {test,expect,type Page} from '@playwright/test';
import AxeBuilder from '@axe-core/playwright';
import type {HouseholdPlan,SavedPlan} from '../app/lib/household-finance';

async function mount(page:Page){
 let saved:SavedPlan[]=[];let failSave=false;let preview:HouseholdPlan|undefined;
 await page.addInitScript(()=>localStorage.setItem('myaaptha.web-session.metadata',JSON.stringify({expiresIn:3600,receivedAtEpochMs:Date.now(),expiresAtEpochMs:Date.now()+3600000})));
 await page.route('**/api/**',async route=>{
  const path=new URL(route.request().url()).pathname,method=route.request().method();let value:unknown=[];
  if(path==='/api/auth/me')value={id:1,username:'Planner',role:'USER'};
  else if(path==='/api/finance/plans/people')value=[{relationshipId:10,name:'Child example',relationship:'Son',birthDate:'2015-05-01',suggestedSupportUntilAge:21}];
  else if(path==='/api/finance/plans'&&method==='GET')value=saved;
  else if((path==='/api/finance/plans'&&method==='POST')||(path==='/api/finance/plans/1'&&method==='PUT')){
   if(failSave){await route.fulfill({status:409,json:{message:'Plan changed on another device. Reload it before saving; your draft has been kept.'}});return;}
   const body=route.request().postDataJSON();value={id:1,version:saved.length?saved[0].version+1:0,data:body.data,updatedAt:'2026-12-05T00:00:00Z'};saved=[value as SavedPlan];
  }else if(path==='/api/finance/plans/1'&&method==='DELETE'){saved=[];await route.fulfill({status:204});return;}
  else if(path==='/api/finance/plans/preview'){
   preview=route.request().postDataJSON();const point={period:'2027',income:120000,spending:48000,net:72000,balance:72000,realBalance:72000};
   value={months:[{...point,period:'2027-01'}],quarters:[{...point,period:'2027 Q1'}],years:[point,{...point,period:'2028',balance:144000,realBalance:140000}],horizons:[{years:5,income:600000,spending:240000,balance:360000,realBalance:360000}],scenarios:[{name:'Base',balance:360000,realBalance:360000},{name:'Cautious',balance:300000,realBalance:300000}],goals:[],incomeCategories:{SALARY:120000},expenseCategories:{RENT:48000},firstYearIncome:120000,firstYearSpending:48000,insights:['First 12 months: cash surplus 72000 INR.'],notice:'Editable assumptions; actual transactions stay separate.'};
  }else if(path==='/api/finance/plans/export'){await route.fulfill({contentType:'text/csv',body:'Period,Currency,Income\r\n2027,INR,120000.00\r\n'});return;}
  else if(path==='/api/finance/reports')value={period:'MONTH',anchor:'2026-12',zone:'Asia/Kolkata',currency:'INR',income:0,spending:0,net:0,transfers:0,categories:{},incomeCategories:{},timeline:[],transactions:[]};
  await route.fulfill({json:value});
 });await page.goto('/finance');return {saved:()=>saved,preview:()=>preview,failSave:(v:boolean)=>{failSave=v;}};
}
async function addItem(page:Page,direction:'income'|'expense',name:string,amount:string){
 const planner=page.getByRole('region',{name:'Income, expenses & household planning'});
 await planner.getByRole('button',{name:direction==='income'?'+ Add income source':'+ Add expense',exact:true}).click();
 const dialog=page.getByRole('dialog',{name:direction==='income'?'Income source editor':'Expense editor'});
 await dialog.getByLabel('Name',{exact:true}).fill(name);await dialog.getByLabel('Amount at start date',{exact:true}).fill(amount);await dialog.getByLabel('Start date',{exact:true}).fill('2027-01-01');
 await dialog.getByRole('button',{name:'Add to plan',exact:true}).click();return planner;
}

test('income and expenses persist as plans, project and export independently of actual transactions',async({page},info)=>{
 const state=await mount(page);const planner=await addItem(page,'income','Monthly salary','10000');await addItem(page,'expense','Home rent','4000');
 await planner.getByLabel('Plan starts',{exact:true}).fill('2027-01-01');await planner.getByRole('button',{name:'Save plan',exact:true}).click();
 await expect.poll(()=>state.saved()[0]?.data.items.length).toBe(2);await expect(planner.getByRole('status')).toHaveText('Household plan saved.');expect(state.saved()[0].data.items.map(i=>i.direction)).toEqual(['INCOME','EXPENSE']);
 await page.reload();await expect(planner.getByText('Monthly salary',{exact:true})).toBeVisible();await expect(planner.getByText('Home rent',{exact:true})).toBeVisible();
 await planner.getByRole('combobox',{name:'Projection horizon',exact:true}).selectOption('5');await planner.getByRole('button',{name:'Calculate projections',exact:true}).click();await expect(planner.getByRole('heading',{name:'5-year outlook',exact:true})).toBeVisible();expect(state.preview()?.items[0].amount).toBe(10000);
 await expect(page.getByRole('heading',{name:'Transaction activity 0'})).toBeVisible();
 expect((await new AxeBuilder({page}).include('.household-planner').withTags(['wcag2a','wcag2aa','wcag21aa']).analyze()).violations).toEqual([]);
 const download=page.waitForEvent('download');await planner.getByRole('button',{name:'Export projection CSV',exact:true}).click();expect((await download).suggestedFilename()).toBe('household-projection.csv');
 expect(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1)).toBeTruthy();await page.screenshot({path:info.outputPath('household-planning.png'),fullPage:true});
});
test('relationship suggestions are reviewed and save conflicts retain the entered income',async({page})=>{
 const state=await mount(page);const planner=page.getByRole('region',{name:'Income, expenses & household planning'});
 await planner.getByText('Family & dependants',{exact:false}).click();await planner.getByText('Choose from relationships',{exact:true}).click();await planner.getByRole('button',{name:/Child example/}).click();
 const editor=page.getByRole('dialog',{name:'Dependant editor'});await expect(editor.getByLabel('Birth date',{exact:true})).toHaveValue('2015-05-01');await expect(editor.getByLabel('Support until age',{exact:true})).toHaveValue('21');await editor.getByLabel('School costs / month',{exact:true}).fill('2000');await editor.getByRole('button',{name:'Add to plan',exact:true}).click();
 await addItem(page,'income','Business income','20000');state.failSave(true);await planner.getByRole('button',{name:'Save plan',exact:true}).click();await expect(planner.getByRole('alert')).toContainText('Plan changed on another device');await expect(planner.getByText('Business income',{exact:true})).toBeVisible();
 state.failSave(false);await planner.getByRole('button',{name:'Save plan',exact:true}).click();await expect.poll(()=>state.saved()[0]?.data.dependants[0]?.relationshipId).toBe(10);expect(state.saved()[0].data.dependants[0].schoolMonthly).toBe(2000);
});
