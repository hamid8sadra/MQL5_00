#include <Math/Alglib/dataanalysis.mqh>
CSSA ssa;
void OnStart(){
   CSSAModel s;
   double x0aray[] = {0.05,0.96,2.04,3.11,3.97,5.03,5.98,7.02,8.02};
   CRowDouble x = CRowDouble(x0aray);
   
   ssa.SSACreate(s); // (CSSAModel &s)
   ssa.SSASetWindow(s, 3); // (CSSAModel &s,int windowwidth)
   ssa.SSAAddSequence(s, x, 3); // (CSSAModel &s,CRowDouble &x,int n) n>=0 x.Size()>=n
   ssa.SSASetAlgoTopKDirect(s, 2);

   CRowDouble trend;
   ssa.SSAForecastLast(s, 3, trend); // (CSSAModel &s,int nticks,CRowDouble &trend) nticks>=1
   //printf("%s\n", trend.tostring(2).c_str()); // EXPECTED: [9.0005,9.9322,10.8051]
}
