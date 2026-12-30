const CACHE_NAME='amir-drive-assets-v1';
const ASSETS=[
 './3d-city-downtown-9-high.glb',
 './peugeot-206(1).glb',
 './gt-race-car.glb',
 './1990s-tuner-coupe.glb'
];
self.addEventListener('install',event=>{
 event.waitUntil((async()=>{
  const cache=await caches.open(CACHE_NAME);
  await Promise.allSettled(ASSETS.map(async path=>{
   try{
    const response=await fetch(path,{cache:'reload'});
    if(response.ok)await cache.put(path,response);
    else throw new Error('HTTP '+response.status+' for '+path);
   }catch(error){console.warn('Asset pre-cache failed',path,error);}
  }));
  await self.skipWaiting();
 })());
});
self.addEventListener('activate',event=>{
 event.waitUntil((async()=>{
  const keys=await caches.keys();
  await Promise.all(keys.filter(key=>key.startsWith('amir-drive-assets-')&&key!==CACHE_NAME).map(key=>caches.delete(key)));
  await self.clients.claim();
 })());
});
self.addEventListener('fetch',event=>{
 const request=event.request;
 if(request.method!=='GET'||new URL(request.url).origin!==self.location.origin)return;
 const path=new URL(request.url).pathname;
 if(!/\.(glb|gltf|bin)$/i.test(path))return;
 event.respondWith((async()=>{
  const cache=await caches.open(CACHE_NAME);
  const cached=await cache.match(request,{ignoreSearch:true});
  if(cached)return cached;
  const response=await fetch(request);
  if(response.ok){
   try{await cache.put(request,response.clone())}catch(error){console.warn('Could not persist asset',path,error)}
  }
  return response;
 })());
});
