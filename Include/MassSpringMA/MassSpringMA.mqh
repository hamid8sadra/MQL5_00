
#ifndef MASS_SPRING_MA_MQH
#define MASS_SPRING_MA_MQH

#property strict

class CMassSpringMA
{
private:
   double m_mass;
   double m_stiffness;
   double m_damping;

   double m_position;
   double m_velocity;

   bool   m_initialized;

public:

   CMassSpringMA()
   {
      m_mass       = 1.0;
      m_stiffness  = 0.1;
      m_damping    = 0.5;

      m_position   = 0.0;
      m_velocity   = 0.0;

      m_initialized = false;
   }

   void Configure(
      const double mass,
      const double stiffness,
      const double damping
   )
   {
      m_mass      = MathMax(mass, 0.000001);
      m_stiffness = MathMax(stiffness, 0.0);
      m_damping   = MathMax(damping, 0.0);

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
   }

   void SetStiffness(const double stiffness)
   {
      m_stiffness = MathMax(stiffness, 0.0);
   }

   void SetDamping(const double damping)
   {
      m_damping = MathMax(damping, 0.0);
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
};

#endif
