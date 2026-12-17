// Swept cross-sections in the handle frame. X runs along the bar.
// Each station is [x, y, z, half-width, half-depth], in thousandths of body height.
function wrapGrip(group,side,material,free=false) {
  const V=T.Vector3;
  function sweep(stations) {
    const rings=[], positions=[], faces=[], steps=16;
    for(let i=0;i<stations.length-1;i++) {
      const a=stations[Math.max(i-1,0)],b=stations[i],c=stations[i+1],d=stations[Math.min(i+2,stations.length-1)];
      for(let j=0;j<4;j++) {
        const t=j/4;
        rings.push(b.map((x,k)=>x+.5*t*(c[k]-a[k]+t*(2*a[k]-5*x+4*c[k]-d[k]+t*(-a[k]+3*x-3*c[k]+d[k])))));
      }
    }
    rings.push(stations[stations.length-1]);
    const centers=rings.map(([x,y,z])=>new V(side*x,y,z));
    const width=new V(1,0,0), depth=new V();
    centers.forEach((p,i)=>{
      const axis=centers[Math.min(i+1,centers.length-1)].clone().sub(centers[Math.max(i-1,0)]).normalize();
      depth.crossVectors(axis,width).normalize();
      width.crossVectors(depth,axis).normalize();
      for(let j=0;j<steps;j++) {
        const theta=j*Math.PI*2/steps;
        const pt=p.clone().addScaledVector(width,rings[i][3]*Math.cos(theta))
          .addScaledVector(depth,rings[i][4]*Math.sin(theta));
        // Conform the inner pads to the 9-unit radius, leaving the knuckles free.
        const radius=Math.hypot(pt.y,pt.z);
        const fit=radius<10 ? 9/radius : radius<13 ? (radius-(13-radius)/3)/radius : 1;
        // Close the fingers into a relaxed fist when there is no handle.
        const close=free ? Math.min(1,Math.max(0,(pt.y+25)/15)) : 0;
        positions.push(pt.x*.001,pt.y*.001*fit,(pt.z*fit-close*Math.max(0,pt.z+6)*.72)*.001);
        if(i){
          const a=(i-1)*steps+j,b=(i-1)*steps+(j+1)%steps;
          faces.push(a,b,a+steps,b,b+steps,a+steps);
        }
      }
    });
    const geo=new T.BufferGeometry();
    geo.setAttribute('position',new T.BufferAttribute(new Float32Array(positions),3));
    const colors=new Float32Array(positions.length);
    for(let k=0;k<positions.length;k+=3) {
      const exposure=Math.min(1,Math.max(0,(positions[k+1]+.03)/.04));
      const tone=.46+.13*exposure;
      colors.set([tone,tone*.99,tone*.96],k);
    }
    geo.setAttribute('color',new T.BufferAttribute(colors,3));
    geo.setIndex(faces);
    geo.computeVertexNormals();
    group.add(new T.Mesh(geo,material));
  }
  // Heel, metacarpals and the arch behind the handle.
  sweep([[0,-43,0,0,0],[0,-35,0,12,10],[0,-27,-1,15,12],
    [0,-20,-4,18,12],[0,-13,-9,21,10],[0,-4,-14,23,6.6],
    [0,3,-14,23,6.3],[0,8,-12,21,5],[0,11,-10,16,2],[0,12,-9,0,0]]);
  // Four different knuckle heights, three phalanges and rounded fingertips.
  for(let i=0;i<4;i++) {
    const x=(i-1.5)*11, size=[1,1.05,.98,.84][i], r=5.55*size;
    const reach=[1,2,0,-3][i];
    sweep([[x*.84,-9,-15,0,0],[x,-2,-15,r,r],[x,6,-14,r*1.05,r],
      [x,12,-10,r,r],[x,15,-3,r*.94,r*.9],[x,15,4,r,r],
      [x,11,11,r*.93,r*.91],[x*.98,5,15,r*.96,r*.96],
      [x*.95,-3-reach,15,r*.84,r*.88],[x*.94,-7-reach,13,r*.67,r*.69],
      [x*.94,-9-reach,12,0,0]]);
  }
  // Opposing thumb rests across index and middle fingers.
  sweep([[-6,-28,0,0,0],[-11,-22,2,8,8],[-16,-16,6,10,9],
    [-21,-10,13,8,7.5],[-21,-5,19,7,7],[-16,0,22,6.4,6.4],
    [-9,3,23,6,6],[-5,4,23,4.5,4.5],[-3,4,23,0,0]]);
}
