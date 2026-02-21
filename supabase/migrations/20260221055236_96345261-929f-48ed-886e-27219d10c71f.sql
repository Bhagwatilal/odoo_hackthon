
-- Create enum types
CREATE TYPE public.vehicle_type AS ENUM ('truck', 'van', 'bike');
CREATE TYPE public.vehicle_status AS ENUM ('available', 'on_trip', 'in_shop', 'retired');
CREATE TYPE public.trip_status AS ENUM ('draft', 'dispatched', 'completed', 'cancelled');
CREATE TYPE public.driver_status AS ENUM ('on_duty', 'off_duty', 'suspended');
CREATE TYPE public.maintenance_status AS ENUM ('new', 'in_progress', 'resolved');
CREATE TYPE public.app_role AS ENUM ('fleet_manager', 'dispatcher', 'safety_officer', 'financial_analyst');

-- Timestamp update function
CREATE OR REPLACE FUNCTION public.update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SET search_path = public;

-- Profiles table
CREATE TABLE public.profiles (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL UNIQUE,
  full_name TEXT NOT NULL DEFAULT '',
  email TEXT NOT NULL DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Users can view all profiles" ON public.profiles FOR SELECT TO authenticated USING (true);
CREATE POLICY "Users can update own profile" ON public.profiles FOR UPDATE TO authenticated USING (auth.uid() = user_id);
CREATE POLICY "Users can insert own profile" ON public.profiles FOR INSERT TO authenticated WITH CHECK (auth.uid() = user_id);

-- User roles table
CREATE TABLE public.user_roles (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL,
  role app_role NOT NULL,
  UNIQUE (user_id, role)
);
ALTER TABLE public.user_roles ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Users can view own roles" ON public.user_roles FOR SELECT TO authenticated USING (auth.uid() = user_id);
CREATE POLICY "Users can insert own role" ON public.user_roles FOR INSERT TO authenticated WITH CHECK (auth.uid() = user_id);

-- Security definer function for role checking
CREATE OR REPLACE FUNCTION public.has_role(_user_id uuid, _role app_role)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.user_roles WHERE user_id = _user_id AND role = _role
  )
$$;

-- Vehicles table
CREATE TABLE public.vehicles (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  license_plate TEXT NOT NULL UNIQUE,
  model TEXT NOT NULL,
  type vehicle_type NOT NULL DEFAULT 'truck',
  max_capacity NUMERIC NOT NULL DEFAULT 0,
  odometer NUMERIC NOT NULL DEFAULT 0,
  status vehicle_status NOT NULL DEFAULT 'available',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
ALTER TABLE public.vehicles ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Authenticated users can view vehicles" ON public.vehicles FOR SELECT TO authenticated USING (true);
CREATE POLICY "Fleet managers can insert vehicles" ON public.vehicles FOR INSERT TO authenticated WITH CHECK (public.has_role(auth.uid(), 'fleet_manager'));
CREATE POLICY "Fleet managers can update vehicles" ON public.vehicles FOR UPDATE TO authenticated USING (public.has_role(auth.uid(), 'fleet_manager'));
CREATE POLICY "Fleet managers can delete vehicles" ON public.vehicles FOR DELETE TO authenticated USING (public.has_role(auth.uid(), 'fleet_manager'));

-- Drivers table
CREATE TABLE public.drivers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  license_number TEXT NOT NULL UNIQUE,
  license_expiry DATE NOT NULL,
  completion_rate NUMERIC NOT NULL DEFAULT 100,
  safety_score NUMERIC NOT NULL DEFAULT 100,
  complaints INTEGER NOT NULL DEFAULT 0,
  status driver_status NOT NULL DEFAULT 'off_duty',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
ALTER TABLE public.drivers ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Authenticated users can view drivers" ON public.drivers FOR SELECT TO authenticated USING (true);
CREATE POLICY "Managers and safety officers can manage drivers" ON public.drivers FOR INSERT TO authenticated WITH CHECK (public.has_role(auth.uid(), 'fleet_manager') OR public.has_role(auth.uid(), 'safety_officer'));
CREATE POLICY "Managers and safety officers can update drivers" ON public.drivers FOR UPDATE TO authenticated USING (public.has_role(auth.uid(), 'fleet_manager') OR public.has_role(auth.uid(), 'safety_officer'));
CREATE POLICY "Managers and safety officers can delete drivers" ON public.drivers FOR DELETE TO authenticated USING (public.has_role(auth.uid(), 'fleet_manager') OR public.has_role(auth.uid(), 'safety_officer'));

-- Trips table
CREATE TABLE public.trips (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  vehicle_id UUID REFERENCES public.vehicles(id) ON DELETE SET NULL,
  driver_id UUID REFERENCES public.drivers(id) ON DELETE SET NULL,
  cargo_weight NUMERIC NOT NULL DEFAULT 0,
  origin TEXT NOT NULL,
  destination TEXT NOT NULL,
  estimated_fuel_cost NUMERIC NOT NULL DEFAULT 0,
  final_odometer NUMERIC,
  status trip_status NOT NULL DEFAULT 'draft',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
ALTER TABLE public.trips ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Authenticated users can view trips" ON public.trips FOR SELECT TO authenticated USING (true);
CREATE POLICY "Dispatchers and managers can insert trips" ON public.trips FOR INSERT TO authenticated WITH CHECK (
  public.has_role(auth.uid(), 'fleet_manager') OR public.has_role(auth.uid(), 'dispatcher')
);
CREATE POLICY "Dispatchers and managers can update trips" ON public.trips FOR UPDATE TO authenticated USING (
  public.has_role(auth.uid(), 'fleet_manager') OR public.has_role(auth.uid(), 'dispatcher')
);
CREATE POLICY "Dispatchers and managers can delete trips" ON public.trips FOR DELETE TO authenticated USING (
  public.has_role(auth.uid(), 'fleet_manager') OR public.has_role(auth.uid(), 'dispatcher')
);

-- Maintenance logs table
CREATE TABLE public.maintenance_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  vehicle_id UUID REFERENCES public.vehicles(id) ON DELETE CASCADE NOT NULL,
  issue TEXT NOT NULL,
  service_date DATE NOT NULL DEFAULT CURRENT_DATE,
  cost NUMERIC NOT NULL DEFAULT 0,
  status maintenance_status NOT NULL DEFAULT 'new',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
ALTER TABLE public.maintenance_logs ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Authenticated users can view maintenance" ON public.maintenance_logs FOR SELECT TO authenticated USING (true);
CREATE POLICY "Fleet managers can insert maintenance" ON public.maintenance_logs FOR INSERT TO authenticated WITH CHECK (public.has_role(auth.uid(), 'fleet_manager'));
CREATE POLICY "Fleet managers can update maintenance" ON public.maintenance_logs FOR UPDATE TO authenticated USING (public.has_role(auth.uid(), 'fleet_manager'));
CREATE POLICY "Fleet managers can delete maintenance" ON public.maintenance_logs FOR DELETE TO authenticated USING (public.has_role(auth.uid(), 'fleet_manager'));

-- Expenses table
CREATE TABLE public.expenses (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  trip_id UUID REFERENCES public.trips(id) ON DELETE CASCADE NOT NULL,
  driver_id UUID REFERENCES public.drivers(id) ON DELETE SET NULL,
  distance NUMERIC NOT NULL DEFAULT 0,
  fuel_cost NUMERIC NOT NULL DEFAULT 0,
  misc_expense NUMERIC NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
ALTER TABLE public.expenses ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Authenticated users can view expenses" ON public.expenses FOR SELECT TO authenticated USING (true);
CREATE POLICY "Managers and analysts can insert expenses" ON public.expenses FOR INSERT TO authenticated WITH CHECK (
  public.has_role(auth.uid(), 'fleet_manager') OR public.has_role(auth.uid(), 'financial_analyst')
);
CREATE POLICY "Managers and analysts can update expenses" ON public.expenses FOR UPDATE TO authenticated USING (
  public.has_role(auth.uid(), 'fleet_manager') OR public.has_role(auth.uid(), 'financial_analyst')
);

-- Audit log table
CREATE TABLE public.audit_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID,
  action TEXT NOT NULL,
  entity_type TEXT NOT NULL,
  entity_id UUID,
  details JSONB,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
ALTER TABLE public.audit_logs ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Authenticated users can view audit logs" ON public.audit_logs FOR SELECT TO authenticated USING (true);
CREATE POLICY "Authenticated users can insert audit logs" ON public.audit_logs FOR INSERT TO authenticated WITH CHECK (auth.uid() = user_id);

-- Triggers for updated_at
CREATE TRIGGER update_profiles_updated_at BEFORE UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();
CREATE TRIGGER update_vehicles_updated_at BEFORE UPDATE ON public.vehicles FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();
CREATE TRIGGER update_drivers_updated_at BEFORE UPDATE ON public.drivers FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();
CREATE TRIGGER update_trips_updated_at BEFORE UPDATE ON public.trips FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();
CREATE TRIGGER update_maintenance_updated_at BEFORE UPDATE ON public.maintenance_logs FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

-- Auto-create profile on signup
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (user_id, full_name, email)
  VALUES (NEW.id, COALESCE(NEW.raw_user_meta_data->>'full_name', ''), NEW.email);
  RETURN NEW;
END;
$$;

CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- Enable realtime for key tables
ALTER PUBLICATION supabase_realtime ADD TABLE public.vehicles;
ALTER PUBLICATION supabase_realtime ADD TABLE public.trips;
ALTER PUBLICATION supabase_realtime ADD TABLE public.drivers;
