
#ifndef MASS_SPRING_MA_MQH
#define MASS_SPRING_MA_MQH

#property strict

class CMassSpringMA
{
private:
   double m_mass;
   double m_stiffness;
   double m_damping;

   //--- Derived parameters
   double m_natural_frequency;   // sqrt(stiffness / mass)
   double m_damping_ratio;       // damping / (2 * sqrt(stiffness * mass))
   double m_wavelength;          // configured wavelength in bars (0 = raw mode)

   double m_position;
   double m_velocity;

   bool   m_initialized;

   //--- Recompute derived parameters from mass, stiffness and damping.
   void UpdateDerivedParameters()
   {
      m_natural_frequency = MathSqrt(m_stiffness / m_mass);

      double critical_damping = 2.0 * MathSqrt(m_stiffness * m_mass);

      m_damping_ratio = (critical_damping > 0.0)
         ? m_damping / critical_damping
         : 0.0;

      //--- Wavelength in bars, meaningful for every configuration.
      m_wavelength = (m_natural_frequency > 0.0)
         ? 1.0 / m_natural_frequency
         : 0.0;
   }

public:

   CMassSpringMA()
   {
      m_mass       = 1.0;
      m_stiffness  = 0.1;
      m_damping    = 0.5;

      //--- Defaults derived from the values above, so both
      //    Configure() overloads describe the same system:
      //      natural frequency = sqrt(0.1 / 1)      = 0.31622776601684
      //      damping ratio     = 0.5 / (2*sqrt(0.1)) = 0.79056941504209
      //      wavelength        = 1 / natural frequency = 3.16227766016838
      //    Configure(1.0, 0.1, 0.5) <->
      //    Configure(3.16227766016838, 0.79056941504209)
      m_natural_frequency = 0.31622776601684;
      m_damping_ratio     = 0.79056941504209;
      m_wavelength        = 3.16227766016838;

      m_position   = 0.0;
      m_velocity   = 0.0;

      m_initialized = false;
   }

   //--- Configure with mass, stiffness and damping.
   void Configure(
      const double mass,
      const double stiffness,
      const double damping
   )
   {
      m_mass      = MathMax(mass, 0.000001);
      m_stiffness = MathMax(stiffness, 0.0);
      m_damping   = MathMax(damping, 0.0);

      UpdateDerivedParameters();

      Reset();
   }

   //--- Configure by wavelength (in bars) and damping ratio, with mass = 1.
   void Configure(
      const double wavelength,
      const double damping_ratio
   )
   {
      m_wavelength = MathMax(wavelength, 0.000001);

      m_mass      = 1.0;
      m_stiffness = 1.0 / (m_wavelength * m_wavelength);
      m_damping   = 2.0 * MathMax(damping_ratio, 0.0) / m_wavelength;

      UpdateDerivedParameters();

      Reset();
   }

   void Reset()
   {
      m_position    = 0.0;
      m_velocity    = 0.0;
      m_initialized = false;
   }

   // Change parameters without resetting state
   void SetMass(const double mass)
   {
      m_mass = MathMax(mass, 0.000001);

      UpdateDerivedParameters();
   }

   void SetStiffness(const double stiffness)
   {
      m_stiffness = MathMax(stiffness, 0.0);

      UpdateDerivedParameters();
   }

   void SetDamping(const double damping)
   {
      m_damping = MathMax(damping, 0.0);

      UpdateDerivedParameters();
   }

   // Change the damping ratio, keeping mass and stiffness.
   void SetDampingRatio(const double damping_ratio)
   {
      double critical_damping = 2.0 * MathSqrt(m_stiffness * m_mass);

      m_damping = MathMax(damping_ratio, 0.0) * critical_damping;

      UpdateDerivedParameters();
   }

   // Change the wavelength in bars, keeping mass and damping ratio.
   void SetWavelength(const double wavelength)
   {
      double wl    = MathMax(wavelength, 0.000001);
      double ratio = m_damping_ratio;

      m_stiffness = m_mass / (wl * wl);
      m_damping   = 2.0 * ratio * m_mass / wl;

      UpdateDerivedParameters();
   }

   double Update(const double target, const double dt = 1.0)
   {
      if(!MathIsValidNumber(target))
         return m_position;

      if(!m_initialized)
      {
         m_position    = target;
         m_velocity    = 0.0;
         m_initialized = true;

         return m_position;
      }

      // Spring-damper equation:
      // m*a + c*v + k*(x-target) = 0

      double acceleration =
         (m_stiffness * (target - m_position)
         - m_damping * m_velocity) / m_mass;

      // Semi-implicit Euler integration.
      if(!MathIsValidNumber(dt) || dt <= 0.0)
         return m_position;


      m_velocity += acceleration * dt;
      m_position += m_velocity * dt;

      return m_position;
   }

   double Value() const
   {
      return m_position;
   }

   double Velocity() const
   {
      return m_velocity;
   }

   bool Initialized() const
   {
      return m_initialized;
   }

   //===============================================================
   // Getters
   //===============================================================

   double GetMass() const
   {
      return m_mass;
   }

   double GetStiffness() const
   {
      return m_stiffness;
   }

   double GetDamping() const
   {
      return m_damping;
   }

   double GetNaturalFrequency() const
   {
      return m_natural_frequency;
   }

   double GetDampingRatio() const
   {
      return m_damping_ratio;
   }

   double GetWavelength() const
   {
      return m_wavelength;
   }
};

#endif
