
#ifndef MASS_SPRING_MA_MQH
#define MASS_SPRING_MA_MQH

#property strict

//--- Allowed range of the artificial spring power.
#define MSMA_MIN_SPRING_POWER 0.1
#define MSMA_MAX_SPRING_POWER 10.0

class CMassSpringMA
{
private:
   double m_mass;
   double m_stiffness;
   double m_damping;

   //--- Artificial spring power: the restoring force is
   //    stiffness * |distance|^spring_power, the distance sign is kept.
   //    1.0 reproduces the classic (linear) Hooke spring.
   double m_spring_power;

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

   //--- Artificial spring: |distance|^power with the distance sign kept.
   //    power == 1.0 gives the classic linear restoring force.
   double SpringForce(const double distance) const
   {
      if(m_spring_power == 1.0)
         return distance;

      double magnitude = MathPow(MathAbs(distance), m_spring_power);

      return (distance < 0.0) ? -magnitude : magnitude;
   }

public:

   CMassSpringMA()
   {
      m_mass         = 1.0;
      m_stiffness    = 0.1;
      m_damping      = 0.5;
      m_spring_power = 2.0;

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

   //--- Configure by natural frequency (rad/bar) and damping factor,
   //    with mass = 1. The factor is measured against the discrete
   //    critical damping of one bar, so 1.0 never overshoots.
   void ConfigureNatural(
      const double omega,
      const double damping_factor
   )
   {
      double w = MathMax(omega, 0.000001);

      m_mass      = 1.0;
      m_stiffness = w * w;
      m_damping   = 2.0 * w;                      // zeta = 1 baseline

      UpdateDerivedParameters();

      m_damping = MathMax(damping_factor, 0.0) * CriticalDampingRatio()
                  * 2.0 * MathSqrt(m_stiffness * m_mass);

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

   // Change the artificial spring power (1.0 = linear, 2.0 = quadratic).
   void SetSpringPower(const double power)
   {
      m_spring_power = MathMin(
         MSMA_MAX_SPRING_POWER,
         MathMax(MSMA_MIN_SPRING_POWER, power)
      );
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

   //--- Critically damped reference of the discrete integrator.
   //    Semi-implicit Euler with step dt is critically damped when the
   //    characteristic polynomial has a double root:
   //       c* = 2*sqrt(k) - k*dt   ->   zeta* = 1 - omega*dt/2
   //    With mass = 1 this depends only on omega and dt, never on the
   //    price scale, so the same reference holds for every symbol.
   double CriticalDampingRatio(const double dt = 1.0) const
   {
      double zeta_crit = 1.0 - 0.5 * m_natural_frequency * dt;

      return (zeta_crit > 0.0) ? zeta_crit : 0.0;
   }

   //--- Change omega = sqrt(k/m) in rad/bar, keeping mass = 1 and the
   //    damping ratio unchanged. Reaction speed: 1/omega bars,
   //    natural period: 2*pi/omega bars.
   void SetNaturalFrequency(const double omega)
   {
      double w     = MathMax(omega, 0.000001);
      double ratio = m_damping_ratio;

      m_mass      = 1.0;
      m_stiffness = w * w;
      m_damping   = 2.0 * MathMax(ratio, 0.0) * w;

      UpdateDerivedParameters();
   }

   //--- Change delta = zeta / zeta*. delta = 1 is critical damping of
   //    this integrator (no overshoot), below 1 overshoots, above 1 is
   //    monotone but slower.
   void SetDampingFactor(const double delta)
   {
      SetDampingRatio(MathMax(delta, 0.0) * CriticalDampingRatio());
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

      // Spring-damper equation with an artificial spring:
      // m*a + c*v + sign(x-target)*k*|x-target|^spring_power = 0

      double distance = target - m_position;

      double acceleration =
         (m_stiffness * SpringForce(distance)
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

   double GetSpringPower() const
   {
      return m_spring_power;
   }

   double GetNaturalFrequency() const
   {
      return m_natural_frequency;
   }

   double GetDampingRatio() const
   {
      return m_damping_ratio;
   }

   double GetDampingFactor(const double dt = 1.0) const
   {
      double zeta_crit = CriticalDampingRatio(dt);

      return (zeta_crit > 0.0) ? m_damping_ratio / zeta_crit : 0.0;
   }

   double GetWavelength() const
   {
      return m_wavelength;
   }
};

#endif
