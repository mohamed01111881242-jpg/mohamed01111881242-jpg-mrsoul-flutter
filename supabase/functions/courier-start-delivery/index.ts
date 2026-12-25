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
  const {data:profile,error:profileErr}=await admin.from("profiles").select("id,role,courier_kind,is_active").eq("user_id",auth.user.id).maybeSingle();
  if(profileErr||!profile||profile.role!=="courier"||profile.courier_kind!=="platform"||profile.is_active!==true)return json(403,{error:"بدء المهمة متاح لمندوب منصة نشط فقط."});
  const body=await req.json();
  const jobId=String(body.delivery_job_id??"");
  const lat=Number(body.start_latitude),lng=Number(body.start_longitude);
  if(!/^[0-9a-f-]{36}$/i.test(jobId)||!Number.isFinite(lat)||!Number.isFinite(lng)||lat < -90||lat>90||lng < -180||lng>180)return json(400,{error:"بيانات المهمة أو موقع البداية غير صحيحة."});
  const {data:job,error:jobErr}=await admin.from("delivery_jobs").select("id,order_id,status,courier_profile_id").eq("id",jobId).eq("courier_profile_id",profile.id).eq("status","assigned").maybeSingle();
  if(jobErr||!job)return json(404,{error:"المهمة غير موجودة أو ليست مسندة إلى حسابك."});
  const {data:order,error:orderErr}=await admin.from("pharmacy_orders").select("delivery_latitude,delivery_longitude").eq("id",job.order_id).single();
  if(orderErr||order?.delivery_latitude==null||order?.delivery_longitude==null)return json(409,{error:"موقع تسليم العميل غير متاح."});
  const {data:stops,error:stopsErr}=await admin.from("delivery_stops").select("latitude,longitude,stop_order").eq("delivery_job_id",jobId).order("stop_order");
  if(stopsErr||!stops?.length||stops.some((s:any)=>s.latitude==null||s.longitude==null))return json(409,{error:"مواقع محطات الصيدليات غير مكتملة."});
  const points=[[lng,lat],...stops.map((s:any)=>[Number(s.longitude),Number(s.latitude)]),[Number(order.delivery_longitude),Number(order.delivery_latitude)]];
  const coordinates=points.map(p=>p.join(",")).join(";");
  const routeUrl="https://router.project-osrm.org/route/v1/driving/"+coordinates+"?overview=false&steps=false";
  const routeResponse=await fetch(routeUrl,{headers:{"Accept":"application/json"}});
  if(!routeResponse.ok)return json(502,{error:"تعذر الوصول إلى خدمة حساب المسار. حاول لاحقًا."});
  const route=await routeResponse.json();
  const meters=route?.routes?.[0]?.distance;
  if(route.code!=="Ok"||!Number.isFinite(meters)||meters<=0||meters>1000000)return json(502,{error:"لم تُرجع خدمة الخرائط مسارًا صالحًا."});
  const distanceKm=Math.round((meters/1000)*1000)/1000;
  const {data:started,error:startErr}=await admin.rpc("courier_start_delivery_server",{
   p_delivery_job_id:jobId,p_courier_profile_id:profile.id,p_start_latitude:lat,p_start_longitude:lng,p_map_distance_km:distanceKm
  });
  if(startErr)return json(409,{error:startErr.message});
  return json(200,{message:"تم بدء المهمة وحساب رسوم التوصيل من مسافة مسار الخريطة.",map_distance_km:distanceKm,delivery_fee_piasters:started?.[0]?.delivery_fee_piasters??null});
 }catch(_e){return json(500,{error:"حدث خطأ غير متوقع أثناء حساب مسار التوصيل."});}
});