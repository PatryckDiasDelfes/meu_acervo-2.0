import { Body, Controller, Get, Header, Put, Req, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { SupabaseAuthGuard, type AccountRequest } from '../auth/auth.module.js';
import { AdminGuard } from './admin.guard.js';
import { AdminService } from './admin.service.js';
import { AdminRoleDto } from './dto/admin-role.dto.js';

@ApiTags('Administração')
@ApiBearerAuth()
@UseGuards(SupabaseAuthGuard)
@Controller('admin')
export class AdminController {
  constructor(private readonly admin: AdminService) {}

  @Get('access')
  @Header('Cache-Control', 'private, no-store')
  @ApiOkResponse({ schema: { type: 'object', properties: { isAdmin: { type: 'boolean' }, isOwner: { type: 'boolean' } } } })
  access(@Req() request: AccountRequest) {
    return this.admin.access(request);
  }

  @Get('catalog/health')
  @UseGuards(AdminGuard)
  @Header('Cache-Control', 'private, no-store')
  @ApiOkResponse({ schema: { type: 'object', properties: { sources: { type: 'array', items: { type: 'object' } } }, additionalProperties: { type: 'number' } } })
  catalogHealth(@Req() request: AccountRequest) {
    return this.admin.catalogHealth(request);
  }

  @Get('accounts')
  @UseGuards(AdminGuard)
  @Header('Cache-Control', 'private, no-store')
  @ApiOkResponse({ schema: { type: 'array', items: { type: 'object' } } })
  accounts(@Req() request: AccountRequest) {
    return this.admin.accounts(request);
  }

  @Put('accounts/role')
  @UseGuards(AdminGuard)
  @ApiOkResponse({ schema: { type: 'object', properties: { id: { type: 'string', format: 'uuid' }, email: { type: 'string', format: 'email' }, role: { type: 'string', enum: ['user', 'admin'] } } } })
  setAccountRole(@Req() request: AccountRequest, @Body() input: AdminRoleDto) {
    return this.admin.setAccountRole(request, input.email.trim(), input.role);
  }
}
