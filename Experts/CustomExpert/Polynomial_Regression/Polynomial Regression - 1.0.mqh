//+------------------------------------------------------------------+
//| Class for finding optimal polynomial fit using BIC                |
//| Inputs: input_data (array), max_degree (int)                     |
//| Outputs: output_values (array combining poly line and predicted), |
//|          optimal_degree (int), std_deviation (double)            |
//+------------------------------------------------------------------+
class CPolyFitOptimizer
{
private:
   vector input_vector;           // Input data as vector (y-values)
   vector x_vector;              // X-values (indices)
   int sample_size;              // Number of samples in input data
   int max_degree;               // Maximum polynomial degree to evaluate
   vector predicted_values;       // Predicted values for optimal polynomial
   double optimal_coefficients[]; // Coefficients of the optimal polynomial
   int optimal_degree;           // Optimal polynomial degree
   matrix poly_x_matrix;         // Polynomial X matrix
   matrix poly_y_matrix;         // Polynomial Y matrix
   matrix betas;                 // Regression coefficients
   double betas_array[];         // Coefficients stored as array
   bool debug;                   // Debug flag for printing matrices

   //+------------------------------------------------------------------+
   //| Helper function to initialize variables                          |
   //+------------------------------------------------------------------+
   void Initialize(double &input_data[], int degree)
   {
      sample_size = ArraySize(input_data);
      input_vector.Resize(sample_size);
      x_vector.Resize(sample_size);
      for (int i = 0; i < sample_size; i++)
      {
         input_vector[i] = input_data[i];
         x_vector[i] = (double)i; // X-values are indices 0 to n-1
      }
      max_degree = MathMax(2, degree); // Ensure minimum degree is 2
      optimal_degree = 2;              // Default to degree 2
      debug = false;                   // Set debug to false by default
   }

   //+------------------------------------------------------------------+
   //| Compute Residual Sum of Squares (RSS)                           |
   //+------------------------------------------------------------------+
   double RSS(vector &predictions)
   {
      if (predictions.Size() != input_vector.Size())
      {
         Print(__FUNCTION__, " Predictions array and input vector don't have the same size");
         return 0.0;
      }
      double sum = 0;
      for (int i = 0; i < (int)input_vector.Size(); i++)
         sum += MathPow(input_vector[i] - predictions[i], 2);
      return sum;
   }

   //+------------------------------------------------------------------+
   //| Compute standard deviation of residuals                          |
   //+------------------------------------------------------------------+
   double CalculateStdDeviation(vector &predictions)
   {
      if (predictions.Size() != input_vector.Size())
      {
         Print(__FUNCTION__, " Predictions array and input vector don't have the same size");
         return 0.0;
      }
      double mean_residual = 0.0;
      double sum_squared_residuals = 0.0;
      for (int i = 0; i < (int)input_vector.Size(); i++)
      {
         double residual = input_vector[i] - predictions[i];
         mean_residual += residual;
         sum_squared_residuals += residual * residual;
      }
      mean_residual /= sample_size;
      double variance = (sum_squared_residuals / sample_size) - (mean_residual * mean_residual);
      return MathSqrt(variance > 0 ? variance : 0);
   }

   //+------------------------------------------------------------------+
   //| Compute polynomial regression for a given degree                 |
   //+------------------------------------------------------------------+
   void PolynomialRegressionFx(ulong degree, vector &predictions)
   {
      ulong order_size = degree + 1;
      poly_x_matrix.Resize(order_size, order_size);
      poly_y_matrix.Resize(order_size, 1);

      // Build Y matrix
      vector x_pow, c;
      for (ulong i = 0; i < poly_y_matrix.Rows(); i++)
      {
         for (ulong j = 0; j < poly_y_matrix.Cols(); j++)
         {
            if (i + j == 0)
               poly_y_matrix[i][j] = input_vector.Sum();
            else
            {
               x_pow = MathPow(x_vector, i);
               c = input_vector * x_pow;
               poly_y_matrix[i][j] = c.Sum();
            }
         }
      }
      if (debug) Print("Polynomials Y matrix\n", poly_y_matrix);

      // Build X matrix
      double pow = 0;
      poly_x_matrix.Resize(order_size, order_size);
      ZeroMemory(x_pow);
      for (ulong i = 0; i < poly_x_matrix.Rows(); i++)
      {
         for (ulong j = 0; j < poly_x_matrix.Cols(); j++)
         {
            pow = (double)(i + j);
            if (pow == 0)
               poly_x_matrix[i][j] = sample_size;
            else
            {
               x_pow = MathPow(x_vector, pow);
               poly_x_matrix[i][j] = x_pow.Sum();
            }
         }
      }
      if (debug) Print("Polynomial X matrix\n", poly_x_matrix);

      // Compute betas
      matrix inv_x_matrix = poly_x_matrix.Inv();
      betas = inv_x_matrix.MatMul(poly_y_matrix);
      if (debug) Print("Betas\n", betas);

      // Generate predictions
      PolyModel(predictions, degree);
   }

   //+------------------------------------------------------------------+
   //| Generate predictions using polynomial model                      |
   //+------------------------------------------------------------------+
   void PolyModel(vector &predictions, ulong degree)
   {
      ulong order_size = degree + 1;
      predictions.Resize(sample_size);
      MatrixToArray(betas, betas_array);
      for (ulong i = 0; i < (ulong)sample_size; i++)
      {
         double sum = 0;
         for (ulong j = 0; j < order_size; j++)
         {
            if (j == 0)
               sum += betas_array[j];
            else
               sum += betas_array[j] * MathPow(x_vector[i], j);
         }
         predictions[i] = sum;
      }
   }

   //+------------------------------------------------------------------+
   //| Convert matrix to array                                         |
   //+------------------------------------------------------------------+
   void MatrixToArray(matrix &mat, double &array[])
   {
      ArrayFree(array);
      ArrayResize(array, (int)(mat.Rows() * mat.Cols()));
      int index = 0;
      for (ulong i = 0; i < mat.Rows(); i++)
         for (ulong j = 0; j < mat.Cols(); j++, index++)
            array[index] = mat[i][j];
   }

   //+------------------------------------------------------------------+
   //| Convert vector to array                                         |
   //+------------------------------------------------------------------+
   void VectorToArray(vector &v, double &array[])
   {
      ArrayResize(array, (int)v.Size());
      for (int i = 0; i < (int)v.Size(); i++)
         array[i] = v[i];
   }

public:
   //+------------------------------------------------------------------+
   //| Constructor                                                     |
   //+------------------------------------------------------------------+
   CPolyFitOptimizer()
   {
      optimal_degree = 2;
      ArrayFree(optimal_coefficients);
      ArrayFree(betas_array);
      debug = false;
   }

   //+------------------------------------------------------------------+
   //| Destructor                                                      |
   //+------------------------------------------------------------------+
   ~CPolyFitOptimizer()
   {
      ArrayFree(optimal_coefficients);
      ArrayFree(betas_array);
   }

   //+------------------------------------------------------------------+
   //| Main function to compute optimal polynomial fit                  |
   //| Input: input_data (array), max_degree_input (int)                |
   //| Output: output_values (array combining poly line and predicted), |
   //|         optimal_degree_out (int), std_deviation_out (double)     |
   //+------------------------------------------------------------------+
   void ComputeOptimalFit(double &input_data[], int max_degree_input, double &output_values[], int &optimal_degree_out, double &std_deviation_out)
   {
      // Initialize input data and parameters
      Initialize(input_data, max_degree_input);

      // Arrays to store BIC values and predictions for each degree
      vector bic_values;
      vector temp_predictions;
      double temp_betas_array[];

      double min_bic = DBL_MAX;
      optimal_degree = 2;

      // Evaluate polynomials from degree 2 to max_degree
      bic_values.Resize(max_degree - 1);
      for (int degree = 2; degree <= max_degree; degree++)
      {
         PolynomialRegressionFx(degree, temp_predictions);
         double rss = RSS(temp_predictions);
         bic_values[degree - 2] = (sample_size * log(rss)) + (degree * log(sample_size));

         // Update optimal degree if BIC is lower
         if (bic_values[degree - 2] < min_bic)
         {
            min_bic = bic_values[degree - 2];
            optimal_degree = degree;
            predicted_values.Copy(temp_predictions);
            MatrixToArray(betas, optimal_coefficients);
         }
      }

      // Compute polynomial line values (same as predicted values in this context)
      vector poly_line_values;
      poly_line_values.Copy(predicted_values);

      // Combine poly_line_values and predicted_values into output_values
      ArrayResize(output_values, 2 * sample_size);
      VectorToArray(poly_line_values, output_values);
      for (int i = 0; i < sample_size; i++)
         output_values[i + sample_size] = predicted_values[i];

      // Compute standard deviation of residuals
      std_deviation_out = CalculateStdDeviation(predicted_values);

      // Output optimal degree
      optimal_degree_out = optimal_degree;

      // Log results
      Print("Optimal Polynomial Degree: ", optimal_degree, " with BIC: ", min_bic, " Std Deviation: ", std_deviation_out);
   }
};
//+------------------------------------------------------------------+