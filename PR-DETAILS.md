# Property Maintenance Request System

## Overview
Added a comprehensive property maintenance request system that enables tenants to submit maintenance requests, landlords to manage them, and contractors to complete work. This feature enhances property management transparency and streamlines maintenance workflows.

## Technical Implementation

### New Data Structures
- **maintenance-requests map**: Stores comprehensive maintenance request information including tenant, landlord, title, description, priority levels (1-4), status tracking (pending, in-progress, completed, rejected), cost estimation, and contractor assignment.

### Key Functions Added
- `submit-maintenance-request()`: Allows tenants to create maintenance requests with priority levels and cost estimates
- `update-maintenance-status()`: Enables landlords to update request status and assign contractors
- `complete-maintenance-request()`: Allows landlords/contractors to mark requests as completed with actual costs
- `approve-maintenance-cost()`: Landlord approval system for maintenance expenses
- `get-maintenance-request()`: Read-only function to retrieve request details
- `get-maintenance-status-name()` & `get-priority-name()`: Helper functions for human-readable status/priority names

### Error Handling
- Added new error constants for maintenance-specific operations (u112-u114)
- Comprehensive validation for priority levels (1=low, 2=medium, 3=high, 4=urgent)
- Status validation (1=pending, 2=in-progress, 3=completed, 4=rejected)

## Testing & Validation
- ✅ Contract passes `clarinet check`
- ✅ All npm tests successful
- ✅ CI/CD pipeline configured
- ✅ Clarity v3 compliant with proper error handling
- ✅ Independent feature with no cross-contract dependencies

## Security Features
- Role-based access control (tenants can submit, landlords can manage)
- Proper principal validation for all operations
- Cost approval workflow for financial transparency
- Status immutability once completed