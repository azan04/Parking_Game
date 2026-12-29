extends Resource
class_name VehicleTuning

@export_group("Vehicle")
@export var vehicle_mass: float
@export var engine_force: float
@export var reverse_force: float
@export var engine_braking_force: float
@export var creep_force: float
@export var creep_speed_mps: float
@export var service_brake_force: float
@export var parking_brake_force: float
@export var handbrake_force: float
@export var maximum_forward_speed: float
@export var maximum_reverse_speed: float
@export var wheel_radius: float
@export var wheelbase: float
@export var track_width: float
@export var wheel_mount_offset_y: float
@export var wheel_rest_length: float
@export var suspension_travel: float
@export var suspension_stiffness: float
@export var suspension_max_force: float
@export var suspension_compression_damping: float
@export var suspension_relaxation_damping: float
@export var tire_friction_slip: float
@export var wheel_roll_influence: float
@export var weight_transfer_height: float
@export var maximum_transfer_acceleration: float
@export var tire_load_sensitivity: float
@export var minimum_grip_multiplier: float
@export var maximum_grip_multiplier: float

@export_group("Chassis")
@export var linear_damp: float
@export var angular_damp: float
@export var center_of_mass_height: float

@export_group("Steering")
@export var max_steer_low_speed: float
@export var max_steer_high_speed: float
@export var speed_sensitive_speed: float
@export var steering_response_curve: float
@export var steering_rise_rate: float
@export var steering_return_rate: float

@export_group("Input")
@export_range(0.0, 0.4) var pedal_deadzone: float
@export_range(0.0, 0.4) var steering_deadzone: float
@export_range(0.0, 0.4) var look_deadzone: float
@export var throttle_response_curve: float
@export var brake_response_curve: float
@export var pedal_response_rate: float

@export_group("Camera")
@export var camera_field_of_view: float
@export var chase_distance: float
@export var chase_height: float
@export var top_down_height: float
@export var camera_follow_speed: float
@export var mouse_sensitivity: float
@export var stick_look_speed: float
@export var camera_collision_radius: float
@export var camera_collision_margin: float

@export_group("Parking Assistance")
@export var mirror_viewport_size: Vector2i
@export var mirror_refresh_interval_s: float
@export var proximity_sensor_range_m: float
@export var proximity_alert_distance_m: float
@export var proximity_beep_near_interval_s: float
@export var proximity_beep_far_interval_s: float
@export var proximity_beep_frequency_hz: float
@export var collision_rumble_weak_motor: float
@export var collision_rumble_strong_motor: float
@export var collision_rumble_duration_s: float
@export var collision_rumble_min_speed_mps: float
