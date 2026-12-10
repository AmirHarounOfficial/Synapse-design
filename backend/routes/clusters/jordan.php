<?php

/*
 | SchooKeep Jordan — every API route, grouped by who may call it.
 | Auto-included inside `auth:sanctum` (routes/domain.php). The role guard
 | decides who may call a route; the controllers then limit the data to the
 | caller's own school, children (parent) or routes (bus driver) via
 | App\Support\Access.
 */

use App\Http\Controllers\Api\ActivityRestrictionController;
use App\Http\Controllers\Api\AnalyticsController;
use App\Http\Controllers\Api\AuditLogController;
use App\Http\Controllers\Api\AuthorizedPersonController;
use App\Http\Controllers\Api\BiasIncidentController;
use App\Http\Controllers\Api\BusRouteController;
use App\Http\Controllers\Api\ChatbotController;
use App\Http\Controllers\Api\ClinicVisitController;
use App\Http\Controllers\Api\DocumentController;
use App\Http\Controllers\Api\DoseAdministrationController;
use App\Http\Controllers\Api\EarlyDismissalController;
use App\Http\Controllers\Api\EmergencyConsentController;
use App\Http\Controllers\Api\EquipmentController;
use App\Http\Controllers\Api\HomeDoseReportController;
use App\Http\Controllers\Api\MedicationController;
use App\Http\Controllers\Api\MessageController;
use App\Http\Controllers\Api\NotificationController;
use App\Http\Controllers\Api\ParentController;
use App\Http\Controllers\Api\PharmacyInventoryController;
use App\Http\Controllers\Api\PickupController;
use App\Http\Controllers\Api\SchoolController;
use App\Http\Controllers\Api\StaffController;
use App\Http\Controllers\Api\StudentController;
use App\Http\Controllers\Api\StudentPromotionController;
use App\Http\Controllers\Api\WeatherAdvisoryController;
use Illuminate\Support\Facades\Route;

// ── Everyone signed in (data limited per role inside the controller) ─────────
Route::middleware('role:nurse,parent,bus_driver')->group(function () {
    Route::get('school', [SchoolController::class, 'show']);
    Route::get('students', [StudentController::class, 'index']);
    Route::get('students/{student}', [StudentController::class, 'show']);
    Route::get('bus-routes', [BusRouteController::class, 'index']);
    Route::get('bus-routes/{bus_route}', [BusRouteController::class, 'show']);
    Route::get('pickups', [PickupController::class, 'index']);
    Route::get('pickups/{pickup}', [PickupController::class, 'show']);
    Route::get('early-dismissals', [EarlyDismissalController::class, 'index']);
    Route::post('early-dismissals/{dismissal}/acknowledge', [EarlyDismissalController::class, 'acknowledge'])
        ->middleware('role:parent,bus_driver');
    Route::get('weather-advisories', [WeatherAdvisoryController::class, 'index']);
    Route::get('weather-advisories/{weatherAdvisory}', [WeatherAdvisoryController::class, 'show']);
    Route::get('notifications', [NotificationController::class, 'index']);
    Route::get('notifications/unread-count', [NotificationController::class, 'unreadCount']);
    Route::post('notifications/read-all', [NotificationController::class, 'readAll']);
    Route::post('notifications/{notification}/read', [NotificationController::class, 'read']);
    Route::get('messages/recipients', [MessageController::class, 'recipientsList']);
    Route::get('messages', [MessageController::class, 'index']);
    Route::get('messages/{message}', [MessageController::class, 'show']);
    Route::post('messages', [MessageController::class, 'store']);
    Route::post('messages/{message}/read', [MessageController::class, 'markRead']);
    Route::post('messages/{message}/reply', [MessageController::class, 'reply']);
    Route::get('bias-incidents', [BiasIncidentController::class, 'index']);
    Route::get('bias-incidents/{biasIncident}', [BiasIncidentController::class, 'show']);
    Route::post('bias-incidents', [BiasIncidentController::class, 'store']);
    Route::post('chatbot/ask', [ChatbotController::class, 'askAi'])->middleware('throttle:20,1');
});

// ── Nurse and parent: health records ─────────────────────────────────────────
Route::middleware('role:nurse,parent')->group(function () {
    Route::get('clinic-visits', [ClinicVisitController::class, 'index']);
    Route::get('clinic-visits/{clinic_visit}', [ClinicVisitController::class, 'show']);
    Route::get('emergency-consents', [EmergencyConsentController::class, 'index']);
    Route::get('emergency-consents/{emergency_consent}', [EmergencyConsentController::class, 'show']);
    Route::get('documents', [DocumentController::class, 'index']);
    Route::get('documents/{document}', [DocumentController::class, 'show']);
    Route::post('documents', [DocumentController::class, 'store']);
    Route::get('students/{student}/medications', [MedicationController::class, 'forStudent']);
    Route::get('medications', [MedicationController::class, 'index']);
    Route::get('medications/{medication}', [MedicationController::class, 'show']);
    Route::post('medications', [MedicationController::class, 'store']);
    Route::post('medications/{medication}/decline', [MedicationController::class, 'decline']);
    Route::post('medications/{medication}/suspend', [MedicationController::class, 'suspend']);
    Route::post('medications/{medication}/resume', [MedicationController::class, 'resume']);
    Route::get('dose-administrations', [DoseAdministrationController::class, 'index']);
    Route::get('home-dose-reports', [HomeDoseReportController::class, 'index']);
    Route::get('activity-restrictions', [ActivityRestrictionController::class, 'index']);
    Route::get('students/{student}/authorized-persons', [AuthorizedPersonController::class, 'index']);
    Route::get('chatbot-conversations', [ChatbotController::class, 'index']);
    Route::get('chatbot-conversations/{chatbot_conversation}', [ChatbotController::class, 'show']);
    Route::post('chatbot-conversations/{chatbot_conversation}/messages', [ChatbotController::class, 'storeMessage']);
});

// ── Parent ───────────────────────────────────────────────────────────────────
Route::middleware('role:parent')->group(function () {
    Route::post('emergency-consents/{emergency_consent}/respond', [EmergencyConsentController::class, 'respond']);
    Route::post('medications/{medication}/authorize', [MedicationController::class, 'authorizeByParent']);
    Route::post('home-dose-reports', [HomeDoseReportController::class, 'store']);
    Route::post('activity-restrictions/{restriction}/acknowledge', [ActivityRestrictionController::class, 'acknowledge']);
    Route::post('students/{student}/authorized-persons', [AuthorizedPersonController::class, 'store']);
    Route::match(['put', 'patch'], 'authorized-persons/{person}', [AuthorizedPersonController::class, 'update']);
    Route::post('authorized-persons/{person}/deactivate', [AuthorizedPersonController::class, 'deactivate']);
    Route::post('authorized-persons/{person}/new-code', [AuthorizedPersonController::class, 'regenerate']);
    Route::post('chatbot-conversations', [ChatbotController::class, 'store']);
});

// ── Nurse and bus driver: handing children over ──────────────────────────────
Route::middleware('role:nurse,bus_driver')->group(function () {
    Route::post('pickups/scan', [PickupController::class, 'scan']);
    Route::post('pickups/{pickup}/release', [PickupController::class, 'release']);
    Route::post('pickups/{pickup}/deny', [PickupController::class, 'deny']);
});

// ── Bus driver ───────────────────────────────────────────────────────────────
Route::middleware('role:bus_driver')->group(function () {
    Route::post('pickups/no-show', [PickupController::class, 'noShow']);
    Route::post('bus-routes/{bus_route}/start', [BusRouteController::class, 'start']);
    Route::post('bus-routes/{bus_route}/finish', [BusRouteController::class, 'finish']);
    Route::post('bus-routes/{bus_route}/events', [BusRouteController::class, 'events']);
});

// ── Nurse: health, students, accounts and running the school's app ────────────
Route::middleware('role:nurse')->group(function () {
    // School and accounts (principal / secretary in the Saudi version)
    Route::match(['put', 'patch'], 'school', [SchoolController::class, 'update']);
    Route::get('staff', [StaffController::class, 'index']);
    Route::get('staff/{user}', [StaffController::class, 'show']);
    Route::post('staff', [StaffController::class, 'store']);
    Route::match(['put', 'patch'], 'staff/{user}', [StaffController::class, 'update']);
    Route::post('staff/{user}/deactivate', [StaffController::class, 'deactivate']);
    Route::post('staff/{user}/reset-password', [StaffController::class, 'resetPassword']);
    Route::get('parents', [ParentController::class, 'index']);
    Route::post('parents/{user}/deactivate', [ParentController::class, 'deactivate']);
    Route::post('parents/{user}/reset-password', [ParentController::class, 'resetPassword']);
    Route::get('parent-invitations', [ParentController::class, 'invitations']);
    Route::post('parent-invitations', [ParentController::class, 'invite']);
    Route::delete('parent-invitations/{invitation}', [ParentController::class, 'revoke']);

    // Student records
    Route::post('students/import', [StudentController::class, 'import']);
    Route::post('students/promote', [StudentPromotionController::class, 'promote']);
    Route::post('students', [StudentController::class, 'store']);
    Route::match(['put', 'patch'], 'students/{student}', [StudentController::class, 'update']);
    Route::delete('students/{student}', [StudentController::class, 'destroy']);
    Route::post('students/{student}/allergens', [StudentController::class, 'addAllergen']);
    Route::delete('allergens/{allergen}', [StudentController::class, 'removeAllergen']);
    Route::delete('students/{student}/guardians/{user}', [StudentController::class, 'removeGuardian']);

    // Clinic, consents, documents
    Route::post('clinic-visits', [ClinicVisitController::class, 'store']);
    Route::match(['put', 'patch'], 'clinic-visits/{clinic_visit}', [ClinicVisitController::class, 'update']);
    Route::post('emergency-consents', [EmergencyConsentController::class, 'store']);
    Route::post('documents/{document}/review', [DocumentController::class, 'review']);

    // Medications (physician approval in the Saudi version)
    Route::match(['put', 'patch'], 'medications/{medication}', [MedicationController::class, 'update']);
    Route::post('medications/{medication}/approve', [MedicationController::class, 'approve']);
    Route::post('medications/{medication}/notify-low-supply', [MedicationController::class, 'notifyLowSupply']);
    Route::post('dose-administrations', [DoseAdministrationController::class, 'store']);
    Route::post('home-dose-reports/{report}/acknowledge', [HomeDoseReportController::class, 'acknowledge']);
    Route::get('pharmacy-inventory/logs', [PharmacyInventoryController::class, 'logs']);
    Route::post('pharmacy-inventory/{pharmacy_inventory}/adjust-stock', [PharmacyInventoryController::class, 'adjustStock']);
    Route::apiResource('pharmacy-inventory', PharmacyInventoryController::class);

    // Gate pickups without QR, early dismissal (security / teacher / front office)
    Route::post('pickups/manual', [PickupController::class, 'manual']);
    Route::post('early-dismissals', [EarlyDismissalController::class, 'store']);
    Route::post('early-dismissals/{dismissal}/complete', [EarlyDismissalController::class, 'complete']);
    Route::post('early-dismissals/{dismissal}/cancel', [EarlyDismissalController::class, 'cancel']);

    // Bus routes set-up
    Route::post('bus-routes', [BusRouteController::class, 'store']);
    Route::match(['put', 'patch'], 'bus-routes/{bus_route}', [BusRouteController::class, 'update']);
    Route::delete('bus-routes/{bus_route}', [BusRouteController::class, 'destroy']);
    Route::put('bus-routes/{bus_route}/students', [BusRouteController::class, 'setStudents']);

    // Activity restrictions (teacher screens in the Saudi version)
    Route::post('activity-restrictions', [ActivityRestrictionController::class, 'store']);
    Route::match(['put', 'patch'], 'activity-restrictions/{restriction}', [ActivityRestrictionController::class, 'update']);

    // Advisories (principal), concern follow-up (counselor), parent questions (secretary)
    Route::post('weather-advisories', [WeatherAdvisoryController::class, 'store']);
    Route::match(['put', 'patch'], 'weather-advisories/{weatherAdvisory}', [WeatherAdvisoryController::class, 'update']);
    Route::delete('weather-advisories/{weatherAdvisory}', [WeatherAdvisoryController::class, 'destroy']);
    Route::match(['put', 'patch'], 'bias-incidents/{biasIncident}/status', [BiasIncidentController::class, 'updateStatus']);
    Route::post('chatbot-conversations/{chatbot_conversation}/resolve', [ChatbotController::class, 'resolve']);

    // Oversight (principal / vice principal)
    Route::get('analytics/overview', [AnalyticsController::class, 'overview']);
    Route::get('analytics/health', [AnalyticsController::class, 'health']);
    Route::get('analytics/clinic-readiness', [AnalyticsController::class, 'clinicReadiness']);
    Route::get('analytics/annual-report', [AnalyticsController::class, 'annualReport']);
    Route::get('audit-logs', [AuditLogController::class, 'index']);
    Route::get('equipment-items', [EquipmentController::class, 'index']);
    Route::match(['put', 'patch'], 'equipment-items/{equipment_item}', [EquipmentController::class, 'update']);
});
