<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * SchooKeep Jordan: the tables and columns the three-role workflows need.
 * Nurse, parent and bus driver take over the work of the removed roles, so
 * the hand-offs that were only on screen in the Saudi version are stored here.
 */
return new class extends Migration
{
    public function up(): void
    {
        // Which students ride which bus, and where they get on and off.
        Schema::create('bus_route_student', function (Blueprint $table) {
            $table->id();
            $table->foreignId('bus_route_id')->constrained()->cascadeOnDelete();
            $table->foreignId('student_id')->constrained()->cascadeOnDelete();
            $table->string('stop_name')->nullable();
            $table->unsignedInteger('stop_order')->default(0);
            $table->timestamps();
            $table->unique(['bus_route_id', 'student_id']);
        });

        // Medication: the parent authorises, the nurse checks the prescription.
        Schema::table('medications', function (Blueprint $table) {
            $table->foreignId('created_by')->nullable()->constrained('users')->nullOnDelete();
            $table->foreignId('parent_authorized_by')->nullable()->constrained('users')->nullOnDelete();
            $table->dateTime('parent_authorized_at')->nullable();
            $table->foreignId('prescription_document_id')->nullable()->constrained('documents')->nullOnDelete();
            $table->string('declined_reason')->nullable();
            $table->foreignId('suspended_by')->nullable()->constrained('users')->nullOnDelete();
            $table->dateTime('suspended_at')->nullable();
            $table->string('suspended_reason')->nullable();
        });

        // A dose the parent gave at home, so the nurse does not give it again.
        Schema::create('home_dose_reports', function (Blueprint $table) {
            $table->id();
            $table->foreignId('student_id')->constrained()->cascadeOnDelete();
            $table->foreignId('medication_id')->nullable()->constrained()->nullOnDelete();
            $table->foreignId('reported_by')->nullable()->constrained('users')->nullOnDelete();
            $table->string('medication_name');
            $table->string('dosage')->nullable();
            $table->dateTime('given_at');
            $table->text('notes')->nullable();
            $table->foreignId('acknowledged_by')->nullable()->constrained('users')->nullOnDelete();
            $table->dateTime('acknowledged_at')->nullable();
            $table->timestamps();
        });

        // The nurse sends a student home; the parent and, for bus riders, the driver are told.
        Schema::create('early_dismissals', function (Blueprint $table) {
            $table->id();
            $table->foreignId('school_id')->constrained()->cascadeOnDelete();
            $table->foreignId('student_id')->constrained()->cascadeOnDelete();
            $table->foreignId('requested_by')->nullable()->constrained('users')->nullOnDelete();
            $table->text('reason');
            $table->dateTime('dismiss_at');
            $table->string('pickup_method')->default('parent'); // parent|authorized_person|bus
            $table->foreignId('bus_route_id')->nullable()->constrained()->nullOnDelete();
            $table->string('status')->default('pending'); // pending|acknowledged|completed|cancelled
            $table->dateTime('parent_acknowledged_at')->nullable();
            $table->dateTime('driver_acknowledged_at')->nullable();
            $table->dateTime('completed_at')->nullable();
            $table->timestamps();
        });

        // Health-based limits on activity (sport, outdoor, diet), set by the nurse.
        Schema::create('activity_restrictions', function (Blueprint $table) {
            $table->id();
            $table->foreignId('student_id')->constrained()->cascadeOnDelete();
            $table->foreignId('created_by')->nullable()->constrained('users')->nullOnDelete();
            $table->string('type'); // sport|outdoor|diet|other
            $table->text('reason');
            $table->date('starts_on');
            $table->date('ends_on')->nullable();
            $table->boolean('active')->default(true);
            $table->dateTime('parent_acknowledged_at')->nullable();
            $table->timestamps();
        });

        // The nurse invites a parent with a code; the parent creates their account with it.
        Schema::create('parent_invitations', function (Blueprint $table) {
            $table->id();
            $table->foreignId('school_id')->constrained()->cascadeOnDelete();
            $table->foreignId('student_id')->constrained()->cascadeOnDelete();
            $table->string('code')->unique();
            $table->string('name');
            $table->string('phone')->nullable();
            $table->string('email')->nullable();
            $table->string('relationship')->nullable();
            $table->foreignId('invited_by')->nullable()->constrained('users')->nullOnDelete();
            $table->foreignId('accepted_by')->nullable()->constrained('users')->nullOnDelete();
            $table->dateTime('accepted_at')->nullable();
            $table->dateTime('expires_at');
            $table->timestamps();
        });

        // Pickups happen at the school gate (nurse) or at a bus stop (driver).
        Schema::table('pickups', function (Blueprint $table) {
            $table->foreignId('handled_by')->nullable()->constrained('users')->nullOnDelete();
            $table->string('location')->default('gate'); // gate|bus_stop
            $table->foreignId('bus_route_id')->nullable()->constrained()->nullOnDelete();
            $table->string('stop_name')->nullable();
        });

        // Concern reports (bullying, incidents) are followed up by the nurse.
        Schema::table('bias_incidents', function (Blueprint $table) {
            $table->foreignId('school_id')->nullable()->constrained()->nullOnDelete();
        });

        // Clinic stock that is not a student's own belongs to one school.
        Schema::table('pharmacy_inventory_items', function (Blueprint $table) {
            $table->foreignId('school_id')->nullable()->index()->constrained()->nullOnDelete();
        });

        Schema::table('audit_logs', function (Blueprint $table) {
            $table->foreignId('school_id')->nullable()->index()->constrained()->nullOnDelete();
        });
    }

    public function down(): void
    {
        Schema::table('audit_logs', fn (Blueprint $t) => $t->dropConstrainedForeignId('school_id'));
        Schema::table('pharmacy_inventory_items', fn (Blueprint $t) => $t->dropConstrainedForeignId('school_id'));
        Schema::table('bias_incidents', fn (Blueprint $t) => $t->dropConstrainedForeignId('school_id'));
        Schema::table('pickups', function (Blueprint $table) {
            $table->dropConstrainedForeignId('handled_by');
            $table->dropConstrainedForeignId('bus_route_id');
            $table->dropColumn(['location', 'stop_name']);
        });
        Schema::dropIfExists('parent_invitations');
        Schema::dropIfExists('activity_restrictions');
        Schema::dropIfExists('early_dismissals');
        Schema::dropIfExists('home_dose_reports');
        Schema::table('medications', function (Blueprint $table) {
            foreach (['created_by', 'parent_authorized_by', 'prescription_document_id', 'suspended_by'] as $fk) {
                $table->dropConstrainedForeignId($fk);
            }
            $table->dropColumn(['parent_authorized_at', 'declined_reason', 'suspended_at', 'suspended_reason']);
        });
        Schema::dropIfExists('bus_route_student');
    }
};
