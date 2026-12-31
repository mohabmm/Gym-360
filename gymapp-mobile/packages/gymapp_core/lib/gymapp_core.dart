/// GymApp Core - Shared package for GymApp Flutter apps.
///
/// Provides models, network layer, theme, widgets, localization,
/// services, utilities, and error handling used across all 3 apps.
library gymapp_core;

// Constants
export 'src/coach_page/coach_page.dart';
export 'src/constants/api_endpoints.dart';
export 'src/constants/app_constants.dart';
export 'src/constants/storage_keys.dart';
export 'src/constants/feature_codes.dart';

// Types (zero-cost value types / ids)
export 'src/types/app_language.dart';
export 'src/types/auth_tokens.dart';
export 'src/types/entity_ids.dart';
export 'src/types/measurements.dart';

// The person's own account
export 'src/account/change_password_dialog.dart';
export 'src/account/new_password_gate.dart';
export 'src/account/new_password_skips.dart';
export 'src/account/password_change.dart';
export 'src/account/password_helper.dart';
export 'src/account/typed_password.dart';

// Models
export 'src/models/user_model.dart';
export 'src/models/gym_model.dart';
export 'src/models/exercise_model.dart';
export 'src/models/workout_model.dart';
export 'src/models/body_metric_model.dart';
export 'src/models/session_model.dart';
export 'src/models/message_model.dart';
export 'src/models/notification_model.dart';
export 'src/models/meal_plan_model.dart';
export 'src/models/payment_model.dart';
export 'src/models/plan_features_model.dart';
export 'src/models/pagination_model.dart';
export 'src/models/api_response_model.dart';
export 'src/models/auth_model.dart';
export 'src/models/announcement_model.dart';
export 'src/models/leaderboard_model.dart';
export 'src/models/trainer_rating_model.dart';
export 'src/models/pending_testimonial_model.dart';
export 'src/models/check_in_model.dart';
export 'src/models/class_model.dart';
export 'src/models/staff_model.dart';
export 'src/models/gym_branding_model.dart';
export 'src/models/food_item_model.dart';
export 'src/models/water_log_model.dart';
export 'src/models/progress_photo_model.dart';
export 'src/models/streak_model.dart';
export 'src/models/session_package_model.dart';
export 'src/models/weekly_availability_model.dart';
export 'src/models/pt_conversion_models.dart';

// Feature flags (per-gym presets + overrides)
export 'src/feature_flags/feature_flag_keys.dart';
export 'src/feature_flags/feature_flags.dart';
export 'src/feature_flags/feature_flag_service.dart';
export 'src/feature_flags/feature_flags_provider.dart';
export 'src/feature_flags/feature_flag_gate.dart';
export 'src/feature_flags/feature_route_guard.dart';
export 'src/feature_flags/feature_flag_signals.dart';

// Progress journey (pt.progress_measurements)
export 'src/progress_journey/progress_journey_model.dart';
export 'src/progress_journey/progress_metric.dart';
export 'src/progress_journey/progress_journey.dart';
export 'src/progress_journey/progress_journey_strings.dart';
export 'src/progress_journey/coach_journey_strings.dart';
export 'src/widgets/media/auth_image.dart';
export 'src/success_stories/success_story.dart';
export 'src/success_stories/success_story_strings.dart';
export 'src/success_stories/before_after_tile.dart';
export 'src/progress_journey/coach_estimate.dart';
export 'src/progress_journey/goal_roadmap.dart';
export 'src/progress_journey/goal_roadmap_strings.dart';
export 'src/progress_journey/widgets/progress_journey_view.dart';
export 'src/progress_journey/widgets/since_day_one_card.dart';
export 'src/progress_journey/widgets/goal_picker_sheet.dart';
export 'src/progress_journey/widgets/check_ins_cards.dart';
export 'src/progress_journey/widgets/check_in_report_sheet.dart';
export 'src/progress_journey/widgets/change_chip.dart' show ChangeChip, toneColor;
export 'src/progress_journey/measurement_form/measurement_rules.dart';
export 'src/progress_journey/measurement_form/measurement_form_controller.dart';
export 'src/progress_journey/measurement_form/measurement_form_strings.dart';
export 'src/progress_journey/measurement_form/widgets/measurement_entry_page.dart';
export 'src/exercise_progress/exercise_progress_model.dart';
export 'src/training_plan/plan_models.dart';
export 'src/training_plan/exercise_media.dart';
export 'src/nutrition/diet_models.dart';
export 'src/nutrition/diet_strings.dart';
export 'src/nutrition/meal_widgets.dart';
export 'src/training_plan/plan_strings.dart';
export 'src/training_plan/challenge_models.dart';
export 'src/training_plan/plan_workout_models.dart';
export 'src/exercise_progress/session_summary_model.dart';
export 'src/exercise_progress/session_insights.dart';
export 'src/exercise_progress/exercise_days.dart';
export 'src/exercise_progress/exercise_insights.dart';
export 'src/exercise_progress/exercise_progress_strings.dart';
export 'src/exercise_progress/coach_board_strings.dart';
export 'src/exercise_progress/session_strings.dart';
export 'src/exercise_progress/recap_strings.dart';
export 'src/exercise_progress/widgets/exercise_progress_view.dart';
export 'src/exercise_progress/progress_stats.dart';
export 'src/exercise_progress/strength_projection.dart';
export 'src/exercise_progress/progress_amounts.dart';
export 'src/exercise_progress/set_lines.dart';
export 'src/exercise_progress/progress_strings.dart';
export 'src/exercise_progress/progress_counts.dart' show ProgressCounts;
export 'src/exercise_progress/progress_milestone_strings.dart';
export 'src/exercise_progress/session_detail_strings.dart';
export 'src/exercise_progress/widgets/progress_hero.dart';
export 'src/exercise_progress/widgets/progress_cards.dart';
export 'src/exercise_progress/widgets/session_feed.dart';
export 'src/exercise_progress/widgets/session_recap_view.dart';
export 'src/exercise_progress/widgets/recap_exercise_card.dart';
export 'src/exercise_progress/widgets/milestone_sheet.dart';
export 'src/exercise_progress/widgets/next_session_plan_card.dart';
export 'src/exercise_progress/widgets/exercise_card.dart';
export 'src/corrections/correction_texts.dart';
export 'src/corrections/taken_back_note.dart';
export 'src/session_answer/session_answer.dart';
export 'src/voice_note/session_voice_note.dart';
export 'src/voice_note/voice_note_strings.dart';
export 'src/voice_note/widgets/voice_note_player.dart';
export 'src/voice_note/widgets/coach_voice_note_card.dart';

// Network
export 'src/net/net_status.dart';
export 'src/net/net_world.dart';
export 'src/net/net_monitor.dart';
export 'src/net/net_providers.dart';
export 'src/net/net_watch.dart';
export 'src/net/net_status_frame.dart';
export 'src/net/unreachable_exception.dart';
export 'src/network/api_base_url.dart';
export 'src/network/api_client.dart';
export 'src/network/interceptors/auth_interceptor.dart';
export 'src/network/interceptors/gym_id_interceptor.dart';
export 'src/network/interceptors/locale_interceptor.dart';
export 'src/network/interceptors/logging_interceptor.dart';
export 'src/network/interceptors/date_time_interceptor.dart';
export 'src/network/interceptors/error_interceptor.dart';
export 'src/network/api_exceptions.dart';
export 'src/network/connection_error_text.dart';
export 'src/network/sign_in_refusal.dart';

// Services
export 'src/services/fcm_service.dart';
export 'src/services/share_file.dart';
export 'src/services/foreground_notification_presenter.dart';
export 'src/services/offline_queue_service.dart';
export 'src/services/secure_storage_key.dart';
export 'src/services/secure_storage_service.dart';
export 'src/services/web_cache_owner.dart';
export 'src/services/connectivity_service.dart';
export 'src/services/chat_requests.dart';
export 'src/services/chat_realtime.dart';
export 'src/services/branding_hub_service.dart';
export 'src/services/live_hub.dart' show KeepTrying;
export 'src/services/telemetry_service.dart';
export 'src/services/telemetry_bootstrap.dart';

// Theme
export 'src/theme/app_theme.dart';
export 'src/theme/app_colors.dart';
export 'src/theme/surface_tones.dart';
export 'src/theme/trend_icons.dart';
export 'src/theme/app_typography.dart';
export 'src/theme/app_spacing.dart';
export 'src/theme/gym_branding.dart';
export 'src/theme/responsive.dart';

// Utils
export 'src/utils/date_formatter.dart';
export 'src/utils/number_formatter.dart';
export 'src/utils/validators.dart';
export 'src/utils/extensions.dart';
export 'src/utils/photo_file.dart';
export 'src/utils/debouncer.dart';
export 'src/utils/plain_text.dart';
export 'src/utils/exercise_labels.dart';
export 'src/utils/arabic_counts.dart';
export 'src/utils/arabic_days.dart';
export 'src/utils/role_claim.dart';
export 'src/utils/telemetry_navigator_observer.dart';

// Widgets
export 'src/widgets/app_button.dart';
export 'src/widgets/app_text_field.dart';
export 'src/widgets/app_card.dart';
export 'src/widgets/icon_tile.dart';
export 'src/widgets/navy_card.dart';
export 'src/widgets/two_line_title.dart';
export 'src/widgets/week_strip.dart';
export 'src/widgets/loading_shimmer.dart';
export 'src/widgets/error_widget.dart';
export 'src/widgets/empty_state.dart';
export 'src/widgets/stat_card.dart';
export 'src/widgets/avatar_widget.dart';
export 'src/widgets/phone_text.dart';
export 'src/widgets/feature_gate.dart';
export 'src/widgets/gym_suspension_overlay.dart';
export 'src/widgets/upgrade_prompt.dart';
export 'src/widgets/rtl_scaffold.dart';
export 'src/widgets/tablet_width.dart';
export 'src/widgets/pdpl_settings_section.dart';
export 'src/widgets/first_problem.dart';
export 'src/widgets/open_tab.dart';
export 'src/widgets/saves_once.dart';
export 'src/widgets/saving_sheet.dart';
export 'src/ocr/ocr_line.dart';
