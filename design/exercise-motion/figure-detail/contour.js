// Sample real triangle/plane intersections, not bind rows or shaded pixels.
// Restrict to the upper-arm patch so the forearm cannot mask a dent.
module.exports=function profile(skin,arm){
  const {rest,pos,geo}=skin,tri=geo.index.array,edges=[];
  const keep=rest.map(p=>p.arm>.90&&p.x>0&&p.y>.632&&p.y<.764);
  for(let i=0;i<tri.length;i+=3)for(let j=0;j<3;j++){
    const a=tri[i+j],b=tri[i+(j+1)%3];
    if(a<b&&keep[a]&&keep[b])edges.push([a,b]);
  }
  const selected=rest.flatMap((p,i)=>keep[i]?[i]:[]);
  const heights=new Float64Array(rest.length),depths=heights.slice();
  const point=new T.Vector3(),direction=new T.Vector3();
  return ()=>{
    const axis=arm.shoulder.clone().sub(arm.elbow).normalize();
    const front=new T.Vector3(0,0,1).projectOnPlane(axis).normalize();
    let dent=0,peak=0;
    for(const yaw of [-.45,0,.45]){
      direction.copy(front).applyAxisAngle(axis,yaw);
      for(const i of selected){
        point.fromArray(pos,i*3).sub(arm.elbow);
        heights[i]=point.dot(axis);
        depths[i]=point.dot(direction);
      }
      const line=Array(47).fill(-Infinity);
      for(const [a,b] of edges){
        const lo=(heights[a]-.034)/.002,hi=(heights[b]-.034)/.002;
        if(hi===lo)continue;
        const start=Math.max(0,Math.ceil(Math.min(lo,hi)));
        const end=Math.min(line.length-1,Math.floor(Math.max(lo,hi)));
        for(let i=start;i<=end;i++)
          line[i]=Math.max(line[i],depths[a]+(depths[b]-depths[a])*(i-lo)/(hi-lo));
      }
      if(!line.every(Number.isFinite))throw Error('missing biceps section');
      // Deepest dip below a chord spanning 12–40 thousandths of height.
      for(let r=3;r<=10;r++)for(let i=r;i<line.length-r;i++)
        dent=Math.max(dent,.5*(line[i-r]+line[i+r])-line[i]);
      if(yaw===0)peak=Math.max(...line);
    }
    return {dent,peak};
  };
};
