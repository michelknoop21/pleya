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
  await signIn(page);await page.goto('/server');await page.getByRole('link',{name:'Proposed changes',exact:true}).click();
  await expect(page.locator(`a[href$="${op}"]`)).toBeVisible();await expectNoAxeViolations(page,'approvals list');
  await page.locator(`a[href$="${op}"]`).click();
  await expect(page.getByText('An agent proposed this')).toBeVisible();
  await expect(page.getByText('U+202E').first()).toBeVisible();
  await expect(page.locator('main bdi b')).toHaveCount(0);
  await expectNoAxeViolations(page,'approval detail');await expectNoHorizontalOverflow(page);
  await page.getByRole('button',{name:'Approve',exact:true}).focus();await page.keyboard.press('Enter');
  await expect(page.getByRole('button',{name:'Execute now'})).toBeVisible();await expect(page.getByRole('status')).toBeFocused();
  expect(await titleOf(request,baseURL!,headers,id)).toBe('Zomer');
  await page.getByRole('button',{name:'Execute now'}).focus();await page.keyboard.press('Enter');
  await expect(page.getByText('This change has been carried out.')).toBeVisible();
  await expect(page.getByRole('button',{name:/Approve|Execute|Cancel/})).toHaveCount(0);
  expect(await titleOf(request,baseURL!,headers,id)).toBe(hostile);
  await request.delete(url(baseURL!,`/playlists/${id}`),{headers});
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
