// World: +Y opposes gravity, +Z toward feet. Length unit = standing figure height.
// Distances are artistic fit parameters for this rig. See README for evidence.
const pressRig = (() => {

  const up=new T.Vector3(0,1,0);
  const restUpper=new T.Vector3(), restLower=new T.Vector3();
  const upperAxis=new T.Vector3(), foreAxis=new T.Vector3();
  function solve(angle,lift,bone) {
    const {upper:upperLength,fore:foreLength}=maleFit;
    const {side,shoulder,elbow,upper,lower,grip}=bone;
    const a=angle*Math.PI/180, c=Math.cos(a), s=Math.sin(a), incline=angle/45;
    // Grip landmark expressed relative to the shoulder in bench space. On an
    // incline, lower closer to the clavicular end of the pec, clear of the chest.
    const along=.063-.042*incline;
    const normal=.104+.014*incline;
    const bottomZ=along*c+normal*s;
    const bottomY=normal*c-along*s;
    // At the bottom the wrist stacks over the elbow in gravity space. Solve
    // lateral reach from bone length instead of uniformly rotating the forearm.
    const elbowY=bottomY-foreLength;
    const reach=Math.sqrt(upperLength**2-elbowY**2);
    const forward=bottomZ/reach;
    const outward=side*Math.sqrt(1-forward**2);
    const start=Math.asin(elbowY/upperLength);
    const finish=Math.PI/2-.032;
    const arc=start+(finish-start)*lift;
    upperAxis.set(outward*Math.cos(arc),Math.sin(arc),forward*Math.cos(arc));
    elbow.copy(shoulder).addScaledVector(upperAxis,upperLength);
    upper.setFromUnitVectors(restUpper.set(side*.039,.01,.157).normalize(),upperAxis);
    // Allow modest inward tracking mid-press. Compensate the initial outward
    // sweep of a low elbow; converge above the shoulder without crossing it.
    const terminal=Math.asin(upperLength*Math.cos(finish)/foreLength);
    const tilt=terminal*lift+(.17+.17*incline)*Math.sin(Math.PI*lift)*(1-lift)**1.45;
    foreAxis.set(-outward*Math.sin(tilt),Math.cos(tilt),-forward*Math.sin(tilt));
    lower.setFromUnitVectors(restLower.set(side*.022,.006,.11).normalize(),foreAxis);
    grip.position.copy(elbow).addScaledVector(foreAxis,foreLength);
    grip.quaternion.setFromUnitVectors(up,foreAxis);
  }
  return {solve};
})();
