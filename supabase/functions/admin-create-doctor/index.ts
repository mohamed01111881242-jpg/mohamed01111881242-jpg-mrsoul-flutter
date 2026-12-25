import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
const cors={"Access-Control-Allow-Origin":"*","Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS"};
Deno.serve(async(req:Request)=>{
 if(req.method==="OPTIONS")return new Response("ok",{headers:cors});
 const json=(status:number,body:Record<string,unknown>)=>new Response(JSON.stringify(body),{status,headers:{...cors,"Content-Type":"application/json"}});
 if(req.method!=="POST")return json(405,{error:"Method not allowed"});
 try{
  const url=Deno.env.get("SUPABASE_URL"),key=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if(!url||!key)return json(500,{error:"Server configuration is incomplete"});
  const token=(req.headers.get("Authorization")??"").replace(/^Bearer\s+/i,"");
  if(!token)return json(401,{error:"يجب تسجيل الدخول أولاً."});
  const admin=createClient(url,key,{auth:{persistSession:false,autoRefreshToken:false}});
  const {data:auth,error:authErr}=await admin.auth.getUser(token);
  if(authErr||!auth.user)return json(401,{error:"جلسة الدخول غير صالحة."});
  const {data:actor,error:actorErr}=await admin.from("profiles").select("id,role,is_active").eq("user_id",auth.user.id).maybeSingle();
  if(actorErr||!actor||actor.role!=="admin"||actor.is_active!==true)return json(403,{error:"إنشاء حساب طبيب متاح لمدير النظام النشط فقط."});
  const body=await req.json(),full_name=String(body.full_name??"").trim(),email=String(body.email??"").trim().toLowerCase(),phoneRaw=String(body.phone??"").trim(),phone=phoneRaw.length?phoneRaw:null,area=String(body.area??"العبور").trim();
  if(full_name.length<2||full_name.length>120)return json(400,{error:"اكتب اسم الطبيب بشكل صحيح."});
  if(!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email))return json(400,{error:"البريد الإلكتروني غير صحيح."});
  if(phone!==null&&(phone.length<7||phone.length>25))return json(400,{error:"اكتب رقم هاتف صحيحًا أو اترك الحقل فارغًا."});
  const {data:invited,error:inviteErr}=await admin.auth.admin.inviteUserByEmail(email,{data:{full_name,requested_role:"doctor"}});
  if(inviteErr||!invited.user)return json(400,{error:inviteErr?.message??"تعذر إرسال دعوة البريد الإلكتروني."});
  const {data:profile,error:profileErr}=await admin.from("profiles").insert({user_id:invited.user.id,full_name,phone,role:"doctor",area,is_active:false}).select("id,full_name,phone,role,is_active").single();
  if(profileErr){await admin.auth.admin.deleteUser(invited.user.id);return json(500,{error:"تعذر إنشاء ملف الطبيب: "+profileErr.message});}
  const specialtyIds=Array.isArray(body.specialty_ids)?[...new Set(body.specialty_ids.map((x:unknown)=>String(x)))].filter((x:string)=>/^[0-9a-f-]{36}$/i.test(x)):[];
  if(specialtyIds.length){
    const {data:valid,error:specErr}=await admin.from("medical_specialties").select("id").in("id",specialtyIds).eq("is_active",true);
    if(specErr||!valid||valid.length!==specialtyIds.length){await admin.from("profiles").delete().eq("id",profile.id);await admin.auth.admin.deleteUser(invited.user.id);return json(400,{error:"تخصص أو أكثر غير صالح."});}
    const rows=specialtyIds.map((specialty_id:string,i:number)=>({doctor_profile_id:profile.id,specialty_id,is_primary:i===0,is_active:true}));
    const {error:linkErr}=await admin.from("doctor_specialties").insert(rows);
    if(linkErr){await admin.from("profiles").delete().eq("id",profile.id);await admin.auth.admin.deleteUser(invited.user.id);return json(500,{error:"تعذر ربط تخصصات الطبيب: "+linkErr.message});}
  }
  return json(200,{message:"تم إرسال دعوة الطبيب. الحساب غير مفعل حتى مراجعة الإدارة، ولن تظهر مواعيده قبل ربطه بعيادة وتفعيل الحساب والجدول وتأكيد الحضور.",doctor:profile});
 }catch(_e){return json(500,{error:"حدث خطأ غير متوقع أثناء إنشاء حساب الطبيب."});}
});