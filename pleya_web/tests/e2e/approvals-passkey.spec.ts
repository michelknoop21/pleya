import {expect,test,type Page} from '@playwright/test';
import {createAgent,loginHeaders} from './approvals-fixture';
import {PASSWORD,USERNAME,expectNoAxeViolations} from './helpers';
import {createTemporaryAccount,deleteTemporaryAccount,signInAs} from './personal-fixture';

// Class C needs a real HTTPS route (web_origin) in front of the disposable stack. PLEYA_E2E_HTTPS_URL names it;
// the host resolves to this machine only inside this browser. Chromium's virtual authenticator holds the passkey.
const HTTPS=process.env['PLEYA_E2E_HTTPS_URL']??'';
test.use({
  ignoreHTTPSErrors:true,
  launchOptions:{args:HTTPS?[`--host-resolver-rules=MAP ${new URL(HTTPS).hostname} 127.0.0.1`,'--ignore-certificate-errors']:[]}
});
test.beforeEach(({},testInfo)=>{
  // One project only: every step here asks for the password, and a second round runs into the server's own limiter.
  test.skip(testInfo.project.name!=='chromium','one round per password limiter window');
  test.skip(process.env['PLEYA_E2E_PERSONAL']!=='1'||!HTTPS,'needs the disposable stack behind HTTPS');
  expect(new URL(HTTPS).hostname).toMatch(/\.test$/);
});

async function owner(page:Page,origin:string):Promise<void>{
  await page.goto(origin);await page.waitForURL('**/login');
  await page.getByLabel('Username').fill(USERNAME);await page.getByLabel('Password',{exact:true}).fill(PASSWORD);
  await page.getByRole('button',{name:'Sign in'}).click();await page.waitForURL(url=>!url.pathname.endsWith('/login'));
}
async function authenticator(page:Page,verified:boolean):Promise<void>{
  const cdp=await page.context().newCDPSession(page);await cdp.send('WebAuthn.enable');
  await cdp.send('WebAuthn.addVirtualAuthenticator',{options:{protocol:'ctap2',transport:'internal',hasResidentKey:true,hasUserVerification:true,isUserVerified:verified,automaticPresenceSimulation:true}});
}
async function addPasskey(page:Page):Promise<void>{
  await page.getByLabel('Name').fill('Virtual key');await page.getByLabel('Your password').fill(PASSWORD);
  await page.getByRole('button',{name:'Continue'}).click();
  await expect(page.getByText('Virtual key was added.')).toBeVisible();
}
async function removePasskey(page:Page):Promise<void>{
  await page.goto(`${HTTPS}/server/passkeys`);await page.getByRole('button',{name:'Remove Virtual key'}).click();
  const dialog=page.getByRole('dialog');await dialog.getByLabel('Your password').fill(PASSWORD);
  await dialog.getByRole('button',{name:'Remove'}).click();await expect(page.getByText('You have no passkeys yet.')).toBeVisible();
}

test('class C: no button without a passkey, then register, approve, execute and remove',async({page,request,baseURL})=>{
  test.setTimeout(90_000);
  const account=await createTemporaryAccount(request,baseURL!);
  // An aborted earlier run can leave a passkey whose virtual authenticator is gone. This stack is disposable.
  const headers=await loginHeaders(request,baseURL!,USERNAME,PASSWORD);const credentials=new URL('/pleya/v1/auth/webauthn/credentials',baseURL!).toString();
  for(const {id} of (await(await request.get(credentials,{headers})).json()).items)await request.delete(`${credentials}/${id}`,{headers,data:{password:PASSWORD}});
  const agent=await createAgent(request,baseURL!,headers);
  const op=await agent.prepare('deleteUser',{path:{id:account.id}});
  await authenticator(page,true);await owner(page,HTTPS);
  await page.goto(`${HTTPS}/server/approvals/${op}`);
  await expect(page.getByText('You do not have a usable passkey yet')).toBeVisible();
  await expect(page.getByRole('button',{name:/Approve/})).toHaveCount(0);
  await page.getByRole('link',{name:'Go to passkeys'}).click();await expectNoAxeViolations(page,'passkeys');
  await addPasskey(page);
  // A second one is first confirmed with the existing passkey; this device then refuses a duplicate.
  await page.getByLabel('Name').fill('Again');await page.getByLabel('Your password').fill(PASSWORD);
  await page.getByRole('button',{name:'Continue'}).click();
  await page.getByRole('button',{name:'Create new passkey'}).click();
  await expect(page.getByText('This device already holds a passkey for this account.')).toBeVisible();
  await page.goto(`${HTTPS}/server/approvals/${op}`);
  await page.getByRole('button',{name:'Approve with passkey'}).click();
  await page.getByRole('button',{name:'Execute now'}).click();
  await expect(page.getByText('This change has been carried out.')).toBeVisible();
  expect(await agent.state(op)).toBe('executed');
  await removePasskey(page);
});

test('class C over plain HTTP says it cannot be done here and sends nothing',async({page,request,baseURL})=>{
  const account=await createTemporaryAccount(request,baseURL!);
  const agent=await createAgent(request,baseURL!,await loginHeaders(request,baseURL!,USERNAME,PASSWORD));
  const op=await agent.prepare('deleteUser',{path:{id:account.id}});
  const approvals:string[]=[];page.on('request',r=>{if(r.url().includes('/approve')&&r.method()==='POST')approvals.push(r.url());});
  await signInAs(page,{...account,username:USERNAME,password:PASSWORD});await page.goto(`/server/approvals/${op}`);
  await expect(page.getByText('Not possible on this connection')).toBeVisible();
  await expect(page.getByRole('button',{name:/Approve/})).toHaveCount(0);
  expect(approvals).toEqual([]);expect(await agent.state(op)).toBe('awaiting_approval');
  await page.getByRole('button',{name:'Cancel proposal'}).click();await expect(page.getByText(/This proposal was cancelled/)).toBeVisible();
  await deleteTemporaryAccount(request,baseURL!,account);
});
