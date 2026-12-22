import {expect,type APIRequestContext} from '@playwright/test';

// A stand-in for the agent: it holds an API token and prepares changes over REST, exactly as the MCP tools do.
export interface Agent{refused:(capability:string,params:Record<string,unknown>)=>Promise<{status:number;code:string}>;prepare:(capability:string,params:Record<string,unknown>)=>Promise<string>;state:(id:string)=>Promise<string>}

const api=(baseURL:string)=>new URL('/pleya/v1/',baseURL).toString();
export async function createAgent(request:APIRequestContext,baseURL:string,session:Record<string,string>,scope:'admin'|'maintenance'='admin'):Promise<Agent>{
  const made=await request.post(`${api(baseURL)}auth/api-tokens`,{headers:session,data:{name:'e2e agent',scope,expires_in_days:1}});
  expect(made.ok(),'create api token').toBe(true);
  const headers={Authorization:`Bearer ${(await made.json()).secret}`};
  const send=(capability:string,params:Record<string,unknown>)=>
    request.post(`${api(baseURL)}management/operations`,{headers,data:{capability,params,idempotency_key:crypto.randomUUID()}});
  return {
    refused:async(capability,params)=>{
      const res=await send(capability,params);return {status:res.status(),code:(await res.json()).error?.code};
    },
    prepare:async(capability,params)=>{
      const res=await send(capability,params);
      expect(res.status(),`prepare ${capability}: ${await res.text()}`).toBe(200);
      return (await res.json()).id;
    },
    state:async id=>(await(await request.get(`${api(baseURL)}management/operations/${id}`,{headers})).json()).state
  };
}
export async function loginHeaders(request:APIRequestContext,baseURL:string,username:string,password:string):Promise<Record<string,string>>{
  const res=await request.post(`${api(baseURL)}auth/login`,{data:{username,password}});expect(res.ok()).toBe(true);
  return {Authorization:`Bearer ${(await res.json()).access_token}`};
}
