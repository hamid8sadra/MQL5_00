#include <Math/Alglib/dataanalysis.mqh>
CSSA ssa;
void OnStart(){

   CSSAModel s1;
   
   CMatrixDouble a1; // array[WindowWidth, NBasis]
   CRowDouble sv1; // array[NBasis]
   
   int w; // windowwidth
   int k; // nbasis
   
   double x0aray[] = {0.009, 0.976, 1.999, 2.984, 3.977, 5.002};
   CRowDouble x0 = CRowDouble(x0aray);
   
   ssa.SSACreate(s1); // (CSSAModel &s)
   ssa.SSASetWindow(s1, 3); // (CSSAModel &s,int windowwidth)
   ssa.SSAAddSequence(s1, x0, 3); // (CSSAModel &s,CRowDouble &x,int n) n>=0 x.Size()>=n
   
   ssa.SSASetAlgoTopKRealtime(s1, 2); // (CSSAModel &s,int topk) topk>=1 
   
   ssa.SSASetPowerUpLength(s1, 3); // (CSSAModel &s,int pwlen); pwlen>=0
   
   double updateits = 1.0;
   ssa.SSAAppendPointAndUpdate(s1, 5.951, updateits); //(CSSAModel &s,double x,double updateits) MathIsValidNumber(x),err: X is not finite
   ssa.SSAGetBasis(s1, a1, sv1, w, k); //(CSSAModel &s,CMatrixDouble &a,CRowDouble &sv,int &windowwidth,int &nbasis) s.m_NBasis>0 s.m_WindowWidth>0 
   
   ssa.SSAAppendPointAndUpdate(s1, 7.074, updateits);
   ssa.SSAGetBasis(s1, a1, sv1, w, k);
   
   ssa.SSAAppendPointAndUpdate(s1, 7.925, updateits);
   ssa.SSAGetBasis(s1, a1, sv1, w, k);
   
   ssa.SSAAppendPointAndUpdate(s1, 8.992, updateits);
   ssa.SSAGetBasis(s1, a1, sv1, w, k);
   
   ssa.SSAAppendPointAndUpdate(s1, 9.942, updateits);
   ssa.SSAGetBasis(s1, a1, sv1, w, k);
   
   ssa.SSAAppendPointAndUpdate(s1, 11.051, updateits);
   ssa.SSAGetBasis(s1, a1, sv1, w, k);
   
   ssa.SSAAppendPointAndUpdate(s1, 11.965, updateits);
   ssa.SSAGetBasis(s1, a1, sv1, w, k);
   
   ssa.SSAAppendPointAndUpdate(s1, 13.047, updateits);
   ssa.SSAGetBasis(s1, a1, sv1, w, k);
   
   ssa.SSAAppendPointAndUpdate(s1, 13.970, updateits);
   ssa.SSAGetBasis(s1, a1, sv1, w, k);
   
   matrix res1 = a1.ToMatrix();
   PrintMatrix(res1);
   //printf("%s\n", a1.tostring(3).c_str()); // EXPECTED: [[0.510607,0.753611],[0.575201,0.058445],[0.639081,-0.654717]]
   
   CSSAModel s2;
   CMatrixDouble a2; // InsertRow(int row); InsertCol(int col); DeleteRow(int row); DeleteCol(int col);
   CRowDouble sv2;

   double x2aray[] = {0.009,0.976,1.999,2.984,3.977,5.002,5.951,7.074,7.925,8.992,9.942,11.051,11.965,13.047,13.970};
   CRowDouble x2 = CRowDouble(x2aray);

   ssa.SSACreate(s2);
   ssa.SSASetWindow(s2, 3);
   ssa.SSAAddSequence(s2, x2, 3);
   ssa.SSASetAlgoTopKDirect(s2, 2);
   ssa.SSAGetBasis(s2, a2, sv2, w, k);
   //printf("%s\n", a2.tostring(3).c_str()); // EXPECTED: [[0.510607,0.753611],[0.575201,0.058445],[0.639081,-0.654717]]
   
}
//+------------------------------------------------------------------+
//|   PrintMatrix                                                    |
//+------------------------------------------------------------------+

void PrintMatrix(matrix &Matrix)
{
   ulong rows = Matrix.Rows();
   ulong cols = Matrix.Cols();
   if(rows>5) rows = 5;
   if(cols>8) cols = 8;
   for(ulong i = 0; i < rows; i++)
   {
      string row = "";
      for(ulong j = 0; j < cols; j++)
         row += StringFormat("%.2f ", Matrix[i][j]); // Format each element
      Print("Row ", i, ": ", row); // Print each row
   }
}
void PrintMatrix(matrix &Matrix, int rows, int cols)
{
   for(int i = 0; i < rows; i++)
   {
      string row = "";
      for(int j = 0; j < cols; j++)
         row += StringFormat("%.2f ", Matrix[i][j]); // Format each element
      Print("Row ", i, ": ", row); // Print each row
   }
}
