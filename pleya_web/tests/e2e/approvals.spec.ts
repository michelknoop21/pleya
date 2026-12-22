import {expect,test,type APIRequestContext} from '@playwright/test';
import {createAgent,loginHeaders} from './approvals-fixture';
import {PASSWORD,USERNAME,expectNoAxeViolations,expectNoHorizontalOverflow,signIn} from './helpers';
import {createTemporaryAccount,deleteTemporaryAccount,signInAs} from './personal-fixture';

// Against the real server: the agent prepares with an API token, the person decides in Pleya Web.
test.beforeEach(({baseURL})=>{
  test.skip(process.env['PLEYA_E2E_PERSONAL']!=='1','personal mutations require the disposable-fixture opt-in');
  expect(new URL(baseURL!).hostname).toBe('127.0.0.1');
});
type Headers=Record<string,string>;
const url=(baseURL:string,path:string)=>new URL(`/pleya/v1${path}`,baseURL).toString();
async function playlist(request:APIRequestContext,baseURL:string,headers:Headers,title:string):Promise<string>{
  const res=await request.post(url(baseURL,'/playlists'),{headers,data:{title}});expect(res.ok(),await res.text()).toBe(true);
  return (await res.json()).id;
}
const titleOf=async(request:APIRequestContext,baseURL:string,headers:Headers,id:string)=>
  (await(await request.get(url(baseURL,`/playlists/${id}`),{headers})).json()).title as string;

test('class A by keyboard: approving changes nothing yet, executing does',async({page,request,baseURL})=>{
  const headers=await loginHeaders(request,baseURL!,USERNAME,PASSWORD);const agent=await createAgent(request,baseURL!,headers);
  const id=await playlist(request,baseURL!,headers,'Zomer');const hostile='<b>Winter</b>\u202Egpj';
  const op=await agent.prepare('updatePlaylist',{path:{playlist_id:id},body:{title:hostile}});
  // Een lange naam staat ingekort in de lijst; axe toetst daarmee ook "nog N tekens".
  const long=await playlist(request,baseURL!,headers,'Lange naam '.repeat(14).trim());await agent.prepare('deletePlaylist',{path:{playlist_id:long}});
  await signIn(page);await page.goto('/server');await page.getByRole('link',{name:'Proposed changes',exact:true}).click();
  await expect(page.locator(`a[href$="${op}"]`)).toBeVisible();await expect(page.locator('.safe__rest').first()).toBeVisible();await expectNoAxeViolations(page,'approvals list');
  await page.locator(`a[href$="${op}"]`).click();
  await expect(page.getByText('An agent proposed this')).toBeVisible();
  await expect(page.getByText('U+202E').first()).toBeVisible();
  await expect(page.locator('main bdi b')).toHaveCount(0);
  await expectNoAxeViolations(page,'approval detail');await expectNoHorizontalOverflow(page);
  await page.getByRole('button',{name:'Approve',exact:true}).focus();await page.keyboard.press('Enter');
  await expect(page.getByRole('button',{name:'Execute now'})).toBeVisible();await expect(page.getByRole('status').first()).toBeFocused();
  expect(await titleOf(request,baseURL!,headers,id)).toBe('Zomer');
  await expect(page.getByRole('button',{name:'Execute now'})).toBeEnabled();await page.getByRole('button',{name:'Execute now'}).focus();await page.keyboard.press('Enter');
  await expect(page.getByText('This change has been carried out.')).toBeVisible();
  await expect(page.getByRole('button',{name:/Approve|Execute|Cancel/})).toHaveCount(0);
  expect(await titleOf(request,baseURL!,headers,id)).toBe(hostile);
  await request.delete(url(baseURL!,`/playlists/${id}`),{headers});await request.delete(url(baseURL!,`/playlists/${long}`),{headers});
});

test('a member decides about their own class A2 change, and closing the dialog approves nothing',async({page,request,baseURL})=>{
  const account=await createTemporaryAccount(request,baseURL!);
  try{
    const agent=await createAgent(request,baseURL!,account.headers,'maintenance');
    await loginHeaders(request,baseURL!,account.username,account.password);
    const sessions=async()=>(await(await request.get(url(baseURL!,'/sessions'),{headers:account.headers})).json()).items as {id:string;current:boolean}[];
    const target=(await sessions()).find(s=>!s.current)!.id;
    const op=await agent.prepare('revokeSession',{path:{id:target}});
    await signInAs(page,account);await page.goto('/admin');await expect(page.getByRole('heading',{name:'Proposed changes'})).toHaveCount(0);
    await page.goto(`/server/approvals/${op}`);
    await page.getByRole('button',{name:'Approve',exact:true}).click();
    const dialog=page.getByRole('dialog',{name:'Approve this?'});
    await expect(dialog).toContainText('What you lose');await expectNoAxeViolations(page,'approve dialog');
    await page.keyboard.press('Escape');await expect(dialog).toHaveCount(0);
    expect(await agent.state(op)).toBe('awaiting_approval');
    await page.getByRole('button',{name:'Approve',exact:true}).click();
    await dialog.getByRole('button',{name:'Approve',exact:true}).click();
    await page.getByRole('button',{name:'Execute now'}).click();
    await expect(page.getByText('This change has been carried out.')).toBeVisible();
    expect((await sessions()).some(s=>s.id===target)).toBe(false);
  }finally{await deleteTemporaryAccount(request,baseURL!,account);}
});

test('a revision conflict removes the approve button and asks for a new proposal',async({page,request,baseURL})=>{
  const headers=await loginHeaders(request,baseURL!,USERNAME,PASSWORD);const agent=await createAgent(request,baseURL!,headers);
  const id=await playlist(request,baseURL!,headers,'Zomer');
  const op=await agent.prepare('updatePlaylist',{path:{playlist_id:id},body:{title:'Winter'}});
  await signIn(page);await page.goto(`/server/approvals/${op}`);
  await expect(page.getByRole('button',{name:'Approve',exact:true})).toBeVisible();
  expect((await request.patch(url(baseURL!,`/playlists/${id}`),{headers,data:{title:'Herfst'}})).ok()).toBe(true);
  await page.getByRole('button',{name:'Approve',exact:true}).click();
  await expect(page.getByText(/Have the agent prepare it again/)).toBeVisible();
  await expect(page.getByRole('button',{name:'Approve',exact:true})).toHaveCount(0);
  await page.getByRole('button',{name:'Cancel proposal'}).click();
  await expect(page.getByText(/This proposal was cancelled/)).toBeVisible();
  expect(await titleOf(request,baseURL!,headers,id)).toBe('Herfst');
  await request.delete(url(baseURL!,`/playlists/${id}`),{headers});
});

// The answer comes straight from a local server, so the next button is there long before the second click.
for(const [width,height] of [[1280,800],[393,852]] as const){
  test(`a double click or a held Enter approves and never executes, at ${width} wide`,async({page,request,baseURL})=>{
    const headers=await loginHeaders(request,baseURL!,USERNAME,PASSWORD);const agent=await createAgent(request,baseURL!,headers);
    const id=await playlist(request,baseURL!,headers,'Zomer');
    await page.setViewportSize({width,height});await signIn(page);
    const executed:string[]=[];page.on('request',r=>{if(r.url().endsWith('/execute'))executed.push(r.url());});
    const approve=page.getByRole('button',{name:'Approve',exact:true});const execute=page.getByRole('button',{name:'Execute now'});
    for(const pause of [0,80,300,700]){
      const op=await agent.prepare('updatePlaylist',{path:{playlist_id:id},body:{title:`Winter ${pause}`}});
      await page.goto(`/server/approvals/${op}`);await approve.scrollIntoViewIfNeeded();
      const box=(await approve.boundingBox())!;const x=box.x+box.width/2;const y=box.y+box.height/2;
      await page.mouse.click(x,y);await page.waitForTimeout(pause);await page.mouse.click(x,y);
      await expect(execute).toBeVisible();
      // Not the same spot either: nothing that decides anything sits under the pointer.
      expect(await page.evaluate(([px,py])=>document.elementFromPoint(px!,py!)?.closest('button')?.textContent?.trim()??'',[x,y])).not.toBe('Execute now');
      await expect(page.getByText('You can execute this now.')).toBeVisible();
      expect(await agent.state(op)).toBe('approved');
    }
    const op=await agent.prepare('updatePlaylist',{path:{playlist_id:id},body:{title:'Winter Enter'}});
    await page.goto(`/server/approvals/${op}`);await approve.focus();
    for(let i=0;i<12;i+=1){await page.keyboard.down('Enter');await page.waitForTimeout(40);}
    await page.keyboard.up('Enter');
    await expect(execute).toBeEnabled();expect(await agent.state(op)).toBe('approved');expect(executed).toEqual([]);
    await request.delete(url(baseURL!,`/playlists/${id}`),{headers});
  });
}

test('the A2 dialog does not let a double click through',async({page,request,baseURL})=>{
  const headers=await loginHeaders(request,baseURL!,USERNAME,PASSWORD);const agent=await createAgent(request,baseURL!,headers);
  const id=await playlist(request,baseURL!,headers,'Zomer');const op=await agent.prepare('deletePlaylist',{path:{playlist_id:id}});
  await signIn(page);await page.goto(`/server/approvals/${op}`);
  await page.getByRole('button',{name:'Approve',exact:true}).dblclick();
  const dialog=page.getByRole('dialog',{name:'Approve this?'});
  if(await dialog.count()===0)await page.getByRole('button',{name:'Approve',exact:true}).click();
  // Op een telefoon valt de tweede klik op de tekst van de dialoog, en die haalt
  // de focus van "Back". Wat telt: de focus blijft in de dialoog, "Back" is de
  // eerstvolgende stop, en er is niets goedgekeurd.
  const back=dialog.getByRole('button',{name:'Back'});
  if(!await back.evaluate((el)=>el===document.activeElement))await page.keyboard.press('Tab');
  await expect(back).toBeFocused();
  expect(await agent.state(op)).toBe('awaiting_approval');
  const confirm=dialog.getByRole('button',{name:'Approve',exact:true});await expect(confirm).toBeEnabled();await confirm.dblclick();
  await expect(page.getByRole('button',{name:'Execute now'})).toBeEnabled();
  expect(await agent.state(op)).toBe('approved');
  await page.getByRole('button',{name:'Cancel proposal'}).click();await expect(page.getByText(/This proposal was cancelled/)).toBeVisible();
  await request.delete(url(baseURL!,`/playlists/${id}`),{headers});
});

test('a field the route does not know never reaches the screen',async({request,baseURL})=>{
  const headers=await loginHeaders(request,baseURL!,USERNAME,PASSWORD);const agent=await createAgent(request,baseURL!,headers);
  const invalid={status:400,code:'session.invalid'};
  expect(await agent.refused('clearHistory',{body:{alleen_ouder_dan:'2020-01-01'}})).toEqual(invalid);
  expect(await agent.refused('clearHistory',{query:{proefdraaien:'ja'}})).toEqual(invalid);
  await agent.prepare('clearHistory',{});
});

test('nothing can be approved while a value is still shortened',async({page,request,baseURL})=>{
  const headers=await loginHeaders(request,baseURL!,USERNAME,PASSWORD);const agent=await createAgent(request,baseURL!,headers);
  const id=await playlist(request,baseURL!,headers,'Zomer');const title=`Zomer ${'lang '.repeat(35)}einde`;
  expect((await request.patch(url(baseURL!,`/playlists/${id}`),{headers,data:{title}})).ok()).toBe(true);
  const op=await agent.prepare('updatePlaylist',{path:{playlist_id:id},body:{title:'Winter'}});
  await signIn(page);await page.goto(`/server/approvals/${op}`);
  const approve=page.getByRole('button',{name:'Approve',exact:true});await expect(approve).toBeDisabled();
  await approve.click({force:true});expect(await agent.state(op)).toBe('awaiting_approval');
  const more=page.getByRole('button',{name:'Show all',exact:true});while(await more.count()>0)await more.first().click();
  await expect(approve).toBeEnabled();await expectNoAxeViolations(page,'expanded proposal');
  await request.delete(url(baseURL!,`/playlists/${id}`),{headers});
});
