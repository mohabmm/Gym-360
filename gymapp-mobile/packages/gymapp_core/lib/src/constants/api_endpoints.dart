import '../types/entity_ids.dart';

/// All API endpoint paths used across the GymApp platform.
/// Base URL is configured per environment in ApiClient.
///
/// Builders take typed ids ([GymId], [SessionId], …) so an id of the wrong
/// entity cannot be spliced into a path.
class ApiEndpoints {
  ApiEndpoints._();

  static const String apiVersion = 'v1';
  static const String basePrefix = '/api/$apiVersion';

  // Observability — client telemetry ingest (mobile → SigNoz via backend).
  static const String clientLogs = '$basePrefix/observability/client-logs';

  // Identity
  static const String login = '$basePrefix/identity/login';
  static const String register = '$basePrefix/identity/register';
  static const String refreshToken = '$basePrefix/identity/refresh-token';
  static const String sendOtp = '$basePrefix/identity/send-otp';
  static const String verifyOtp = '$basePrefix/identity/verify-otp';
  static const String profile = '$basePrefix/identity/profile';
  static const String linkGym = '$basePrefix/identity/link-gym';
  static const String myData = '$basePrefix/identity/my-data';
  static const String deleteAccount = '$basePrefix/identity/account';
  static const String consent = '$basePrefix/identity/consent';
  static const String forgotPassword = '$basePrefix/identity/forgot-password';
  static const String resetPassword = '$basePrefix/identity/reset-password';
  /// POST multipart `file`: the signed-in person's own picture.
  static const String profilePhoto = '$basePrefix/identity/profile/photo';
  static const String changePassword = '$basePrefix/identity/change-password';
  static const String socialLogin = '$basePrefix/identity/social-login';
  // Owner principals pick the gym their token is scoped to (returns new tokens).
  static const String selectGym = '$basePrefix/identity/select-gym';
  static const String identityStaffCreateUser =
      '$basePrefix/identity/users/staff-create';
  static const String identityStaffLookupUser =
      '$basePrefix/identity/users/staff-lookup';
  static const String identityStaffLinkExisting =
      '$basePrefix/identity/users/staff-link-existing';
  // Creates (or reuses) a Trainer user; a new one's first password comes back once (the shared one, or one of
  // their own when the super admin switched that on), an existing one keeps theirs.
  static const String identityStaffCreateTrainer =
      '$basePrefix/identity/users/staff-create-trainer';
  // Gives somebody of the gym a new random password, said once in the answer: reception to members and
  // coaches, a manager also to receptionists, the owner to all the staff.
  static String identityFirstPassword(UserId userId) =>
      '$basePrefix/identity/users/$userId/first-password';

  // Gyms
  static const String gyms = '$basePrefix/gyms';
  static String gymById(GymId id) => '$basePrefix/gyms/$id';
  static String gymBranding(GymId id) => '$basePrefix/gyms/$id/branding';
  static String gymOperatingHours(GymId id) =>
      '$basePrefix/gyms/$id/operating-hours';
  static String gymSeasonalHours(GymId id) =>
      '$basePrefix/gyms/$id/seasonal-hours';
  static String gymSections(GymId id) => '$basePrefix/gyms/$id/sections';
  static String gymSessionPolicy(GymId id) =>
      '$basePrefix/gyms/$id/session-policy';

  @Deprecated('BE endpoint is /session-policy (singular). Use gymSessionPolicy(id).')
  static String gymSessionPolicies(GymId id) =>
      '$basePrefix/gyms/$id/session-policy';
  static String gymAmenities(GymId id) => '$basePrefix/gyms/$id/amenities';
  static String gymStaff(GymId id) => '$basePrefix/gyms/$id/staff';
  static String gymStaffCreate(GymId id) =>
      '$basePrefix/gyms/$id/staff/create';
  static String gymSettings(GymId id) => '$basePrefix/gyms/$id/settings';
  static String gymTestingMode(GymId gymId) =>
      '$basePrefix/gyms/$gymId/settings/testing-mode';
  static String kioskPin(GymId gymId) => '$basePrefix/gyms/$gymId/kiosk-pin';
  static String kioskPinVerify(GymId gymId) =>
      '$basePrefix/gyms/$gymId/kiosk-pin/verify';

  // Check-in — BE requires gymId in path: /api/v1/gyms/{gymId}/check-in
  static String checkIn(GymId gymId) => '$basePrefix/gyms/$gymId/check-in';
  static String checkInHistory(GymId gymId) =>
      '$basePrefix/gyms/$gymId/check-ins';

  /// The signed-in member's own check-ins (member app).
  static String myCheckInHistory(GymId gymId) =>
      '$basePrefix/gyms/$gymId/check-ins/me';

  @Deprecated('Use checkIn(gymId). BE requires gymId in URL path.')
  static const String checkInQr = '$basePrefix/gyms/check-in/qr';
  @Deprecated('Use checkIn(gymId). BE requires gymId in URL path.')
  static const String checkInNumber = '$basePrefix/gyms/check-in/number';

  // Classes — BE: /api/v1/gyms/{gymId}/classes[/{classId}[/book | /bookings/{bookingId}]]
  static String gymClasses(GymId gymId) => '$basePrefix/gyms/$gymId/classes';
  static String gymClassById(GymId gymId, ClassId classId) =>
      '$basePrefix/gyms/$gymId/classes/$classId';
  static String bookGymClass(GymId gymId, ClassId classId) =>
      '$basePrefix/gyms/$gymId/classes/$classId/book';
  static String cancelGymClassBooking(
          GymId gymId, ClassId classId, BookingId bookingId) =>
      '$basePrefix/gyms/$gymId/classes/$classId/bookings/$bookingId';
  static String gymClassWaitlist(GymId gymId, ClassId classId) =>
      '$basePrefix/gyms/$gymId/classes/$classId/waitlist';
  static String gymClassAttendance(GymId gymId, ClassId classId) =>
      '$basePrefix/gyms/$gymId/classes/$classId/attendance';

  @Deprecated('Use gymClasses(gymId). BE requires gymId in URL path.')
  static const String classes = '$basePrefix/gyms/classes';
  @Deprecated('Use gymClassById(gymId, classId). BE requires gymId in URL path.')
  static String classById(ClassId id) => '$basePrefix/gyms/classes/$id';
  @Deprecated('Use bookGymClass/cancelGymClassBooking.')
  static String classBookings(ClassId id) =>
      '$basePrefix/gyms/classes/$id/bookings';
  @Deprecated('Use gymClassWaitlist(gymId, classId).')
  static String classWaitlist(ClassId id) =>
      '$basePrefix/gyms/classes/$id/waitlist';
  @Deprecated('Use gymClassAttendance(gymId, classId).')
  static String classAttendance(ClassId id) =>
      '$basePrefix/gyms/classes/$id/attendance';

  // Announcements — BE requires gymId in the URL path.
  static String gymAnnouncements(GymId gymId) =>
      '$basePrefix/gyms/$gymId/announcements';
  static String gymAnnouncementById(GymId gymId, AnnouncementId id) =>
      '$basePrefix/gyms/$gymId/announcements/$id';

  @Deprecated('BE requires gymId in path. Use gymAnnouncements(gymId).')
  static const String announcements = '$basePrefix/gyms/announcements';
  @Deprecated('BE requires gymId in path. Use gymAnnouncementById(gymId, id).')
  static String announcementById(AnnouncementId id) =>
      '$basePrefix/gyms/announcements/$id';

  // Training
  static const String exercises = '$basePrefix/training/exercises';
  static String exerciseById(ExerciseId id) => '$basePrefix/training/exercises/$id';
  static const String customExercises =
      '$basePrefix/training/exercises/custom';
  static const String workouts = '$basePrefix/training/workouts';
  static String workoutById(WorkoutId id) => '$basePrefix/training/workouts/$id';
  static const String workoutTemplates = '$basePrefix/training/templates';
  static const String programs = '$basePrefix/training/programs';
  static String programById(ProgramId id) => '$basePrefix/training/programs/$id';
  static const String workoutLogs = '$basePrefix/training/workout-logs';
  static String workoutLogById(WorkoutLogId id) =>
      '$basePrefix/training/workout-logs/$id';
  // BE route is /training/assignments/workout (POST to assign).
  // GET for the trainee's own assignments is at /training/workout-assignments.
  static const String assignWorkout =
      '$basePrefix/training/assignments/workout';
  static const String workoutAssignments =
      '$basePrefix/training/workout-assignments';
  static String workoutAssignmentById(WorkoutAssignmentId id) =>
      '$basePrefix/training/workout-assignments/$id';

  // pt.training_plan
  static const String planTemplates = '$basePrefix/training/plan-templates';
  static String planTemplateById(String id) => '$basePrefix/training/plan-templates/$id';
  static String duplicatePlanTemplate(String id) => '$basePrefix/training/plan-templates/$id/duplicate';
  static const String planPrograms = '$basePrefix/training/plan-programs';
  static String planProgramByKey(String key) => '$basePrefix/training/plan-programs/${Uri.encodeComponent(key)}';
  static const String trainingPlans = '$basePrefix/training/plans';
  static String trainingPlanById(String id) => '$basePrefix/training/plans/$id';
  static String savePlanAsTemplate(String id) => '$basePrefix/training/plans/$id/save-as-template';
  static String traineePlans(String traineeId) => '$basePrefix/training/trainees/$traineeId/plans';
  /// pt.starter_plan: may the coach give this client only a 3-day starter plan?
  static String traineePlanAccess(String traineeId) => '$basePrefix/training/trainees/$traineeId/plan-access';
  /// pt.starter_plan (staff): a member's coach and whether the monthly programs are open.
  static const String planUnlocks = '$basePrefix/training/plan-unlocks';
  static const String planExercises = '$basePrefix/training/plan-exercises';
  static const String myPlan = '$basePrefix/training/me/plan';
  static const String myPlanProgress = '$basePrefix/training/me/plan-progress';
  // mem.first_month_challenge
  static const String myChallenge = '$basePrefix/training/me/challenge';
  static const String challengeAwards = '$basePrefix/training/challenge/awards';
  static String challengeAwardDelivered(String awardId) => '$basePrefix/training/challenge/awards/$awardId/delivered';
  static String traineePlanProgress(String traineeId) => '$basePrefix/training/trainees/$traineeId/plan-progress';
  static String planNudge(String traineeId) => '$basePrefix/training/trainees/$traineeId/plan-nudge';
  static const String coachPlanOverview = '$basePrefix/training/coach/plan-overview';
  static const String planSettings = '$basePrefix/training/plan-settings';

  // Progress
  static const String bodyMetrics = '$basePrefix/progress/body-metrics';
  static const String inBodyScan = '$basePrefix/progress/body-metrics/inbody';
  static const String progressPhotos = '$basePrefix/progress/photos';
  static String progressPhotoById(ProgressPhotoId id) =>
      '$basePrefix/progress/photos/$id';
  /// PUT { date }: the day the photo was taken.
  static String progressPhotoDate(ProgressPhotoId id) => '${progressPhotoById(id)}/date';

  /// Multipart progress-photo upload (file, angle, date, notes).
  static const String progressPhotoUpload = '$basePrefix/progress/photos/upload';

  /// pt.success_stories.
  static const String successStories = '$basePrefix/progress/stories';
  static const String mySuccessStories = '$basePrefix/progress/stories/mine';
  static const String pendingSuccessStories = '$basePrefix/progress/stories/pending';
  static String successStory(String id) => '$basePrefix/progress/stories/$id';
  static String approveSuccessStory(String id) => '$basePrefix/progress/stories/$id/approve';
  static String takeDownSuccessStory(String id) => '$basePrefix/progress/stories/$id/take-down';
  static String rejectSuccessStory(String id) => '$basePrefix/progress/stories/$id/reject';

  static const String progressDashboard = '$basePrefix/progress/dashboard';
  static const String streaks = '$basePrefix/progress/streaks';
  static String clientProgress(ClientId clientId) =>
      '$basePrefix/progress/clients/$clientId';
  // pt.progress_measurements: progress since day one + goal
  static const String progressJourney = '$basePrefix/progress/journey';
  static const String progressGoal = '$basePrefix/progress/goal';
  static String clientProgressJourney(ClientId clientId) =>
      '$basePrefix/progress/clients/$clientId/journey';
  static String clientProgressGoal(ClientId clientId) =>
      '$basePrefix/progress/clients/$clientId/goal';

  // Scheduling
  static const String sessions = '$basePrefix/scheduling/sessions';
  static String sessionById(SessionId id) =>
      '$basePrefix/scheduling/sessions/$id';
  static String sessionConfirm(SessionId id) =>
      '$basePrefix/scheduling/sessions/$id/confirm';
  static String sessionStart(SessionId id) =>
      '$basePrefix/scheduling/sessions/$id/start';
  static String sessionComplete(SessionId id) =>
      '$basePrefix/scheduling/sessions/$id/complete';
  static String sessionTrainerLog(SessionId id) =>
      '$basePrefix/scheduling/sessions/$id/trainer-log';
  static String sessionMemberLog(SessionId id) =>
      '$basePrefix/scheduling/sessions/$id/member-log';
  static String sessionExerciseLogs(SessionId sessionId) =>
      '$basePrefix/scheduling/sessions/$sessionId/exercise-logs';
  static String sessionExerciseLogById(SessionId sessionId, ExerciseLogId logId) =>
      '$basePrefix/scheduling/sessions/$sessionId/exercise-logs/$logId';
  // pt.voice_session_log: the coach's voice report on a session.
  static String sessionVoiceNote(SessionId sessionId) =>
      '$basePrefix/scheduling/sessions/$sessionId/voice-note';
  static String sessionVoiceNoteAudio(SessionId sessionId) =>
      '$basePrefix/scheduling/sessions/$sessionId/voice-note/audio';
  static String sessionVoiceNoteTranscript(SessionId sessionId) =>
      '$basePrefix/scheduling/sessions/$sessionId/voice-note/transcript';
  static String sessionVoiceNoteTranscribe(SessionId sessionId) =>
      '$basePrefix/scheduling/sessions/$sessionId/voice-note/transcribe';
  static const String upcomingSessions =
      '$basePrefix/scheduling/sessions/upcoming';
  static const String trainerAvailability =
      '$basePrefix/scheduling/availability';
  // BE exposes bookable slots at /scheduling/available-slots (NOT /availability/slots).
  static const String availableSlots =
      '$basePrefix/scheduling/available-slots';
  static const String weeklyAvailability =
      '$basePrefix/scheduling/availability/week';
  static const String blockDate =
      '$basePrefix/scheduling/availability/block-date';
  static const String unblockDate =
      '$basePrefix/scheduling/availability/unblock-date';
  static const String recurringSessions =
      '$basePrefix/scheduling/sessions/recurring';
  static const String sessionStats =
      '$basePrefix/scheduling/sessions/stats';

  @Deprecated('BE has no /availability/slots. Use availableSlots (= /scheduling/available-slots) which requires trainerId, gymId, date.')
  static const String availabilitySlots =
      '$basePrefix/scheduling/available-slots';

  @Deprecated('BE has no GET /availability/blocked-dates. Fetch GET /scheduling/availability and read blockedDates from the response.')
  static const String blockedDates =
      '$basePrefix/scheduling/availability';

  @Deprecated('BE has no /scheduling/booking-requests. Use sessions with status=pending filter.')
  static const String bookingRequests =
      '$basePrefix/scheduling/sessions';
  @Deprecated('BE has no /scheduling/booking-requests/{id}. Use sessionById.')
  static String bookingRequestById(SessionId id) =>
      '$basePrefix/scheduling/sessions/$id';

  // Nutrition
  static const String foodLog = '$basePrefix/nutrition/food-log';
  static const String waterLog = '$basePrefix/nutrition/water-log';
  static String waterEntry(String entryId) => '$waterLog/entries/$entryId';
  static const String waterLogTarget = '$basePrefix/nutrition/water-log/target';
  static const String foodLogSummary = '$basePrefix/nutrition/food-log/summary';
  static const String mealPlans = '$basePrefix/nutrition/meal-plans';
  static String mealPlanById(MealPlanId id) =>
      '$basePrefix/nutrition/meal-plans/$id';
  static String assignMealPlan(MealPlanId mealPlanId) =>
      '$basePrefix/nutrition/meal-plans/$mealPlanId/assign';
  // Trainee's own currently-assigned meal plan (PRD /me endpoints).
  static const String myMealPlan = '$basePrefix/nutrition/me/meal-plan';
  // Ready Egyptian diets (coach) and today's meals (member).
  static const String calorieTarget = '$basePrefix/nutrition/calorie-target';
  static const String readyDiets = '$basePrefix/nutrition/ready-diets';
  static String readyDietByKey(String key) => '$basePrefix/nutrition/ready-diets/${Uri.encodeComponent(key)}';
  static const String dietFoods = '$basePrefix/nutrition/diet-foods';
  // The coach's own diet templates, and who they can give one to.
  static const String dietTemplates = '$basePrefix/nutrition/diet-templates';
  static String dietTemplateById(String id) => '$dietTemplates/$id';
  static String dietTemplatePreview(String id) => '$dietTemplates/$id/preview';
  static String dietTemplateShare(String id) => '$dietTemplates/$id/share';
  static const String dietClients = '$basePrefix/nutrition/diet-clients';
  static String clientDiet(String clientId) => '$basePrefix/nutrition/clients/$clientId/diet';
  static const String myMealsToday = '$basePrefix/nutrition/me/meal-plan/today';
  static String myMealDone(int index) => '$basePrefix/nutrition/me/meal-plan/today/$index/done';
  // BE name is /food-database (search the Egyptian food DB).
  static const String foodDatabase = '$basePrefix/nutrition/food-database';
  static String clientFoodLog(ClientId clientId) =>
      '$basePrefix/nutrition/clients/$clientId/food-log';

  @Deprecated('BE uses /nutrition/food-database. Use foodDatabase.')
  static const String foodItems = '$basePrefix/nutrition/food-database';
  @Deprecated('No BE endpoint at /nutrition/food-items/{id}.')
  static String foodItemById(FoodItemId id) =>
      '$basePrefix/nutrition/food-database/$id';
  @Deprecated('BE exposes /nutrition/clients/{id}/food-log. Use clientFoodLog.')
  static String clientNutrition(ClientId clientId) =>
      '$basePrefix/nutrition/clients/$clientId/food-log';

  // Notifications (cross-cutting; lives under top-level /notifications)
  static const String deviceTokens = '$basePrefix/notifications/device-tokens';

  // Communication
  static const String conversations = '$basePrefix/communication/conversations';
  static String conversationById(ConversationId id) =>
      '$basePrefix/communication/conversations/$id';
  static String messages(ConversationId conversationId) =>
      '$basePrefix/communication/conversations/$conversationId/messages';
  static const String notifications = '$basePrefix/communication/notifications';
  static const String notificationsUnreadCount =
      '$basePrefix/communication/notifications/unread-count';
  static const String notificationsReadAll =
      '$basePrefix/communication/notifications/read-all';
  static String notificationMarkRead(NotificationId id) =>
      '$basePrefix/communication/notifications/$id/read';
  @Deprecated('BE has no /communication/notifications/{id}. Use notificationMarkRead(id) for PUT mark-as-read.')
  static String notificationById(NotificationId id) =>
      '$basePrefix/communication/notifications/$id';
  static const String notificationPreferences =
      '$basePrefix/communication/notification-preferences';
  static const String broadcast = '$basePrefix/communication/broadcast';

  // Billing
  static String trainerEarnings(TrainerId trainerId) =>
      '$basePrefix/billing/trainers/$trainerId/earnings';
  static const String payments = '$basePrefix/billing/payments';
  static String paymentById(PaymentId id) => '$basePrefix/billing/payments/$id';
  static String voidPayment(PaymentId paymentId) =>
      '$basePrefix/billing/payments/$paymentId/void';
  // BE path is /billing/plans (NOT /billing/membership-plans).
  static const String membershipPlans = '$basePrefix/billing/plans';
  // BE path is /billing/packages (NOT /billing/session-packages).
  static const String sessionPackages = '$basePrefix/billing/packages';
  static const String packageTemplates =
      '$basePrefix/billing/package-templates';
  static String packageTemplateById(PackageTemplateId id) =>
      '$basePrefix/billing/package-templates/$id';
  /// What was written down about one package's money (GET), and money received for it (POST).
  static String packagePayments(SessionPackageId id) => '$sessionPackages/$id/payments';

  /// POST: the payment was written down wrongly; it stays in the history with the reason.
  static String packagePaymentCorrect(SessionPackageId id, PaymentId payment) =>
      '${packagePayments(id)}/$payment/correct';

  /// POST { reason, givenBack, paymentMethod, paymentId, sessionsLeft }: what is left of it is cancelled.
  static String packageCancel(SessionPackageId id) => '$sessionPackages/$id/cancel';

  /// POST: more money of a cancelled package is given back.
  static String packageRefunds(SessionPackageId id) => '$sessionPackages/$id/refunds';

  /// POST { totalPrice, reason }: only the price was wrong; the package goes on.
  static String packagePrice(SessionPackageId id) => '$sessionPackages/$id/price';

  /// Members whose paid package is used up and who have not bought the next one.
  static const String finishedPackages = '$sessionPackages/finished';
  // BE path is /billing/packages/assign.
  static const String assignPackage = '$basePrefix/billing/packages/assign';
  // Ad-hoc trainer assignment without a template (member detail quick flow).
  static const String quickAssignPackage =
      '$basePrefix/billing/packages/quick-assign';
  static const String planFeatures = '$basePrefix/billing/plan-features';

  /// Resolved per-gym feature flags (pt_module / business presets + overrides).
  static const String featureFlagsMe = '$basePrefix/feature-flags/me';

  // ---- PT module ----
  /// Coach logs a session in one tap: POST { memberId, notes? }.
  static const String sessionQuickLog = '$basePrefix/scheduling/sessions/quick-log';

  // pt.exercise_progress: the coach's numbers per exercise, for the member and the coach.
  static const String myExerciseProgress = '$basePrefix/scheduling/me/exercise-progress';
  static String clientExerciseProgress(ClientId clientId) =>
      '$basePrefix/scheduling/clients/$clientId/exercise-progress';

  static String sessionMemberConfirm(String id) => '$basePrefix/scheduling/sessions/$id/member-confirm';
  static String sessionMemberDispute(String id) => '$basePrefix/scheduling/sessions/$id/member-dispute';
  /// The coach undoes a session he recorded today.
  static String sessionUndo(String id) => '$basePrefix/scheduling/sessions/$id/undo';
  /// The desk takes a session back: { reason } unless the member disputed it.
  static String sessionReverse(String id) => '$basePrefix/scheduling/sessions/$id/reverse';
  static const String sessionsForReview = '$basePrefix/scheduling/sessions/review';
  static const String trialsNotConverted = '$basePrefix/billing/trials/not-converted';
  static const String ptDashboard = '$basePrefix/billing/pt-dashboard';
  /// pt.trial_recap — coach POSTs { note, recommendedSessions }; trainee GETs their latest plan.
  static String trialRecap(String packageId) => '$basePrefix/billing/trials/$packageId/recap';
  /// The plans the coach already sent after a trial.
  static const String sentTrialRecaps = '$basePrefix/billing/trials/recaps';
  static const String myTrialRecap = '$basePrefix/billing/trials/my-recap';
  /// pt.package_interest — trainee POSTs { sourcePackageId }; desk GETs ?state=pending|converted|dismissed|all.
  static const String packageInterest = '$basePrefix/billing/package-interest';
  /// Trainee's own pending request: `{pending, interestId, sourcePackageId, createdAt}`.
  static const String packageInterestMine = '$basePrefix/billing/package-interest/mine';
  static String packageInterestDismiss(String id) => '$basePrefix/billing/package-interest/$id/dismiss';
  static const String bodyMetricsForClient = '$basePrefix/progress/body-metrics/client';
  // Trainer's view of all their clients' active packages.
  static const String myClientPackages =
      '$basePrefix/billing/packages/my-clients';
  static String memberBalance(MemberId memberId) =>
      '$basePrefix/billing/members/$memberId/balance';
  static String billingMemberPayments(MemberId memberId) =>
      '$basePrefix/billing/members/$memberId/payments';
  static const String revenue = '$basePrefix/billing/revenue';
  static const String revenueByTrainer = '$basePrefix/billing/revenue/by-trainer';
  // Trainee's own packages and payments (PRD /me endpoints).
  static const String myPackages = '$basePrefix/billing/me/packages';
  static const String myPayments = '$basePrefix/billing/me/payments';

  @Deprecated('BE has no /billing/session-packages/{id}. Use sessionPackages with filters.')
  static String sessionPackageById(SessionPackageId id) =>
      '$basePrefix/billing/packages/$id';
  @Deprecated('BE has no /billing/session-packages/active. Use myClientPackages (trainer scope).')
  static const String activePackages =
      '$basePrefix/billing/packages/my-clients';
  @Deprecated('BE has no /billing/session-packages/client/{clientId}. Use sessionPackages with memberId filter.')
  static String clientPackages(ClientId clientId) =>
      '$basePrefix/billing/packages';

  // Gamification
  static const String leaderboards = '$basePrefix/gamification/leaderboards';
  static String leaderboardByType(LeaderboardType type) =>
      '$basePrefix/gamification/leaderboards/$type';
  static const String myLeaderboardPosition =
      '$basePrefix/gamification/leaderboards/my-position';
  static const String leaderboardOptOut =
      '$basePrefix/gamification/leaderboards/opt-out';
  static const String trainerRatings =
      '$basePrefix/gamification/trainer-ratings';
  static const String testimonialsPending =
      '$basePrefix/gamification/testimonials/pending';
  static String trainerPublicProfile(TrainerId trainerId) =>
      '$basePrefix/gamification/trainers/$trainerId/public-profile';
  static String trainerDetailedRatings(TrainerId trainerId) =>
      '$basePrefix/gamification/trainers/$trainerId/ratings';
  static String trainerTestimonials(TrainerId trainerId) =>
      '$basePrefix/gamification/trainers/$trainerId/testimonials';
  static const String trainerLeaderboard =
      '$basePrefix/gamification/trainers/leaderboard';
  static const String coachOfTheMonth =
      '$basePrefix/gamification/trainers/coach-of-the-month';

  @Deprecated('BE has no /gamification/trainers/my-ratings. Use trainerPublicProfile(trainerId) for summary, trainerDetailedRatings(trainerId) for list.')
  static const String myRatings =
      '$basePrefix/gamification/trainers/my-ratings';

  // Members (gym staff perspective) — BE requires gymId in the URL path.
  static String gymMembers(GymId gymId) => '$basePrefix/gyms/$gymId/members';
  static String gymMemberById(GymId gymId, MemberId memberId) =>
      '$basePrefix/gyms/$gymId/members/$memberId';
  static String gymMemberPayments(GymId gymId, MemberId memberId) =>
      '$basePrefix/gyms/$gymId/members/$memberId/payments';
  static String gymMemberFreeze(GymId gymId, MemberId memberId) =>
      '$basePrefix/gyms/$gymId/members/$memberId/freeze';
  static String gymMemberUnfreeze(GymId gymId, MemberId memberId) =>
      '$basePrefix/gyms/$gymId/members/$memberId/unfreeze';
  static String gymMemberNotes(GymId gymId, MemberId memberId) =>
      '$basePrefix/gyms/$gymId/members/$memberId/notes';
  static String gymMemberOnboarding(GymId gymId, MemberId memberId) =>
      '$basePrefix/gyms/$gymId/members/$memberId/onboarding';

  @Deprecated('BE requires gymId in path. Use gymMembers(gymId).')
  static const String members = '$basePrefix/gyms/members';
  @Deprecated('BE requires gymId in path. Use gymMemberById(gymId, memberId).')
  static String memberById(MemberId id) => '$basePrefix/gyms/members/$id';
  @Deprecated('Use gymMemberPayments(gymId, memberId).')
  static String memberPayments(MemberId id) =>
      '$basePrefix/gyms/members/$id/payments';
  @Deprecated('Use gymMemberFreeze(gymId, memberId).')
  static String freezeMember(MemberId id) =>
      '$basePrefix/gyms/members/$id/freeze';
  @Deprecated('Use gymMemberUnfreeze(gymId, memberId).')
  static String unfreezeMember(MemberId id) =>
      '$basePrefix/gyms/members/$id/unfreeze';

  // Trainers (gym staff perspective) — BE requires gymId in the URL path.
  static String gymTrainers(GymId gymId) => '$basePrefix/gyms/$gymId/trainers';
  /// Who a coach is, for their clients: name, photo, a word about themselves, specialities.
  static String gymTrainer(GymId gymId, TrainerId trainerId) => '$basePrefix/gyms/$gymId/trainers/$trainerId';

  /// PUT: what the signed-in coach writes about themselves on that page.
  static String myTrainerPage(GymId gymId) => '$basePrefix/gyms/$gymId/trainers/me/profile';

  /// Adds a coach who signed up in the coach app, by the phone or email they signed up with.
  static const String identityStaffAddRegisteredTrainer = '$basePrefix/identity/users/staff-add-registered-trainer';

  /// A coach's clients, their sessions left, and the sessions given this month.
  static String gymTrainerWork(GymId gymId, TrainerId trainerId) => '${gymTrainers(gymId)}/$trainerId/work';

  /// The coach no longer works at the gym, and who goes on with the clients.
  static String gymTrainerLeaves(GymId gymId, TrainerId trainerId) => '${gymTrainers(gymId)}/$trainerId/leave';

  /// A receptionist or manager no longer works at the gym.
  static String gymStaffLeaves(GymId gymId, UserId userId) => '${gymStaff(gymId)}/$userId/leave';
  static String gymTrainerRate(GymId gymId, TrainerId trainerId) =>
      '$basePrefix/gyms/$gymId/trainers/$trainerId/rate';

  @Deprecated('BE requires gymId in path. Use gymTrainers(gymId).')
  static const String trainers = '$basePrefix/gyms/trainers';
  @Deprecated('No BE endpoint at /gyms/trainers/{id}. Use gymTrainerRate for rate, gymTrainers to list.')
  static String trainerById(TrainerId id) => '$basePrefix/gyms/trainers/$id';

  // Analytics — BE requires gymId in path: /gyms/{gymId}/analytics
  static String gymAnalyticsByGym(GymId gymId) =>
      '$basePrefix/gyms/$gymId/analytics';

  // Pro-gated: hour × day-of-week heatmap over a configurable range.
  static String gymPeakHoursByGym(GymId gymId) =>
      '$basePrefix/gyms/$gymId/analytics/peak-hours';

  @Deprecated('BE requires gymId in path. Use gymAnalyticsByGym(gymId).')
  static const String gymAnalytics = '$basePrefix/gyms/analytics';
  @Deprecated('BE requires gymId in path. Use gymPeakHoursByGym(gymId).')
  static const String gymAnalyticsPeakHours =
      '$basePrefix/gyms/analytics/peak-hours';
  @Deprecated('No BE endpoint at /gyms/analytics/revenue. Use billing revenue.')
  static const String gymAnalyticsRevenue =
      '$basePrefix/gyms/analytics/revenue';
  @Deprecated('No BE endpoint at /gyms/analytics/churn.')
  static const String gymAnalyticsChurn = '$basePrefix/gyms/analytics/churn';
  @Deprecated('No BE endpoint at /gyms/analytics/retention.')
  static const String gymAnalyticsRetention =
      '$basePrefix/gyms/analytics/retention';
}
